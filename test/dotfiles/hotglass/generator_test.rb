# frozen_string_literal: true

require 'test_helper'
require 'stringio'
require 'tmpdir'
require 'yaml'
require 'support/hotglass_tokens'

describe Dotfiles::Hotglass::Generator do
  def tree(tokens: HotglassTokens.tokens, design: "<!-- hotglass:tokens:begin -->\nold\n<!-- hotglass:tokens:end -->\n")
    Dir.mktmpdir('hotglass') do |root|
      dir = File.join(root, 'config', 'hotglass')
      FileUtils.mkdir_p(File.join(dir, 'templates'))
      FileUtils.mkdir_p(File.join(root, 'config', 'satty'))
      File.write(File.join(dir, 'tokens.yml'), YAML.dump(tokens))
      Dotfiles::Hotglass::Generator::TEMPLATES.each_key { File.write(File.join(dir, 'templates', it), '<%= c(:accent) %>') }
      File.write(File.join(dir, Dotfiles::Hotglass::Generator::T3CODE_CSS), 'a { color: <%= c(:accent) %>; }')
      File.write(File.join(dir, 'DESIGN.md'), design)
      %w[starship.toml satty/config.toml].each do |name|
        File.write(File.join(root, 'config', name), "a\n# hotglass:begin\nold\n# hotglass:end\nb\n")
      end
      yield dir
    end
  end

  def run_in(dir, *argv, out: StringIO.new, err: StringIO.new)
    Dotfiles::Hotglass::Generator.run(argv, dir:, stdout: out, stderr: err)
  end

  describe '.run' do
    it 'prints the contrast table for --check' do
      tree do |dir|
        out = StringIO.new
        run_in(dir, '--check', out:)

        assert_includes out.string, '  window   over white  accent'
      end
    end

    it 'fails --check when a check fails' do
      tree(tokens: HotglassTokens.tokens(minimum: 30)) { |dir| assert_equal 1, run_in(dir, '--check') }
    end

    it 'passes --check when every check passes' do
      tree { |dir| assert_equal 0, run_in(dir, '--check') }
    end

    it 'writes nothing when the audit fails' do
      tree(tokens: HotglassTokens.tokens(minimum: 30)) do |dir|
        run_in(dir)

        refute_path_exists File.join(dir, 'colors.css')
      end
    end

    it 'says which checks failed' do
      tree(tokens: HotglassTokens.tokens(minimum: 30)) do |dir|
        err = StringIO.new
        run_in(dir, err:)

        assert_includes err.string, 'hotglass: contrast audit failed — nothing written'
      end
    end

    it 'writes nothing when a marker block is missing' do
      tree(design: "no markers\n") do |dir|
        run_in(dir)

        refute_path_exists File.join(dir, 'colors.css')
      end
    end

    it 'says which file lost its markers' do
      tree(design: "no markers\n") do |dir|
        err = StringIO.new
        run_in(dir, err:)

        assert_equal "hotglass: marker block not found in DESIGN.md — nothing written\n", err.string
      end
    end

    it 'renders the templates to their outputs' do
      tree do |dir|
        run_in(dir)

        assert_equal '#FF52AB', File.read(File.join(dir, '../waybar/menus/menus.css'))
      end
    end

    it 'replaces the marker blocks, keeping the markers' do
      tree do |dir|
        run_in(dir)

        assert_match(
          /\Aa\n# hotglass:begin\n# GENERATED.*\n# hotglass:end\nb\n\z/m,
          File.read(File.join(dir, '../starship.toml'))
        )
      end
    end

    it 'writes the T3 Code theme with its stylesheet rendered' do
      tree do |dir|
        run_in(dir)
        theme = JSON.parse(File.read(File.join(dir, '../../.t3/userdata/themes/hotglass.json')))

        assert_equal 'a { color: #FF52AB; }', theme.fetch('css')
      end
    end

    it 'writes the icon theme beside the config directory' do
      tree do |dir|
        run_in(dir)

        assert_path_exists File.join(dir, '../../.local/share/icons/hotglass/index.theme')
      end
    end

    it 'reports what it wrote' do
      tree do |dir|
        out = StringIO.new
        run_in(dir, out:)

        assert out.string.start_with?('hotglass: contrast ok (12 checks); wrote 9 templates')
      end
    end
  end

  describe '.plan' do
    it 'leaves a file without its markers unplanned' do
      tree(design: "no markers\n") do |dir|
        assert_nil Dotfiles::Hotglass::Generator.plan(
          HotglassTokens.tokens,
          lambda { |path|
            File.read(File.join(dir, path))
          }
        )
                                                .fetch('DESIGN.md')
      end
    end
  end

  describe '.splice' do
    let(:item) { Dotfiles::Hotglass::Generator::Splice.new(path: 'x', start: '<a>', stop: '</a>', block: 'new') }

    it 'gives nothing when the markers are missing' do
      assert_nil Dotfiles::Hotglass::Generator.splice('plain', item)
    end

    it 'replaces what sits between the markers' do
      assert_equal "x <a>\nnew\n</a> y", Dotfiles::Hotglass::Generator.splice('x <a>old</a> y', item)
    end
  end
end
