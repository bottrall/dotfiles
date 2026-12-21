# frozen_string_literal: true

module Dotfiles::Hotglass::Icons
  Palette = Data.define(
    :body, #: String
    :outline, #: String
    :mark, #: String
    :accent #: String
  )

  BLANK_MIMETYPES = %w[
    application-octet-stream application-x-generic application-x-addon application-x-firmware
    application-x-sharedlib application-certificate font-x-generic model
  ].freeze #: Array[String]

  INDEX = <<~THEME.freeze #: String
    # #{Dotfiles::Hotglass::HEADER}
    [Icon Theme]
    Name=hotglass
    Comment=hotglass generated icon theme
    Inherits=Adwaita
    Directories=scalable/places,scalable/mimetypes

    [scalable/places]
    Context=Places
    Size=64
    MinSize=8
    MaxSize=512
    Type=Scalable

    [scalable/mimetypes]
    Context=MimeTypes
    Size=64
    MinSize=8
    MaxSize=512
    Type=Scalable
  THEME

  extend self

  # @rbs colors: Hash[Symbol, Dotfiles::Hotglass::color]
  # @rbs return: Hash[String, String]
  def theme(colors)
    palette = Palette.new(
      body: Dotfiles::Hotglass::Colors.css(colors.fetch(:fill_active)),
      outline: Dotfiles::Hotglass::Colors.css(colors.fetch(:text_tertiary)),
      mark: Dotfiles::Hotglass::Colors.css(colors.fetch(:text_secondary)),
      accent: "##{colors.fetch(:accent).first}"
    )
    {
      'index.theme' => INDEX,
      **places(palette.mark).to_h { |name, glyph| ["scalable/places/#{name}.svg", folder(glyph, palette)] },
      **mimetypes(palette.mark).to_h { |name, marks| ["scalable/mimetypes/#{name}.svg", page(marks, palette)] }
    }
  end

  private

  # @rbs mark: String
  # @rbs return: Hash[String, String]
  def places(mark)
    {
      'folder' => '', 'folder-open' => '', 'inode-directory' => '', 'folder-remote' => '',
      'folder-documents' => stroke(mark, 'M24 29 h16 M24 35 h16 M24 41 h10'),
      'folder-download' => stroke(mark, 'M32 27 v13 M26 35 l6 6 l6 -6'),
      'folder-music' => stroke(mark, 'M25 43 v-7 M32 43 v-11 M39 43 v-9', 4),
      'folder-pictures' => %(<rect x="24" y="27" width="4.5" height="4.5" fill="#{mark}"/>) +
        %(<path d="M22 43 l8 -11 l5 7 l3 -4 l6 8 z" fill="#{mark}"/>),
      'folder-videos' => %(<path d="M28 29 l11 7 l-11 7 z" fill="#{mark}"/>),
      'folder-templates' => stroke(mark, 'M26 28 h12 v14 h-12 z', 2.5),
      'folder-publicshare' => stroke(mark, 'M26 43 l11 -10 M37 33 h-6.5 M37 33 v6.5'),
      'user-desktop' => stroke(mark, 'M24 28 h16 v10 h-16 z M32 38 v5', 2.5)
    }
  end

  # @rbs mark: String
  # @rbs return: Hash[String, String]
  def mimetypes(mark)
    text_lines = stroke(mark, 'M23 32 h18 M23 39 h18 M23 46 h11')
    exec_prompt = stroke(mark, 'M22 33 l7 6.5 l-7 6.5') + stroke(mark, 'M33 46 h9')
    image = %(<rect x="23" y="25" width="5" height="5" fill="#{mark}"/>) +
            %(<path d="M20 46 l9 -13 l6 8 l4 -5 l7 10 z" fill="#{mark}"/>)
    audio = stroke(mark, 'M24 46 v-9 M32 46 v-15 M40 46 v-11', 4)
    package = stroke(mark, 'M32 24 v5 M32 33 v5 M32 42 v5', 4)
    grid = stroke(mark, 'M23 30 h18 v16 h-18 z M23 38 h18 M32 30 v16', 2.5)
    screen = stroke(mark, 'M22 30 h20 v12 h-20 z M32 42 v5', 2.5)
    {
      'text-x-generic' => text_lines, 'text-x-preview' => text_lines, 'application-pdf' => text_lines,
      'x-office-document' => text_lines, 'x-office-document-template' => text_lines,
      'x-office-addressbook' => text_lines,
      'text-x-script' => exec_prompt, 'application-x-executable' => exec_prompt,
      'text-html' => stroke(mark, 'M26 33 l-6 6.5 l6 6.5 M38 33 l6 6.5 l-6 6.5'),
      'image-x-generic' => image, 'x-office-drawing' => image, 'audio-x-generic' => audio,
      'video-x-generic' => %(<path d="M27 31 l13 8.5 l-13 8.5 z" fill="#{mark}"/>),
      'package-x-generic' => package, 'x-package-repository' => package,
      'x-office-spreadsheet' => grid, 'x-office-spreadsheet-template' => grid,
      'x-office-presentation' => screen, 'x-office-presentation-template' => screen,
      'inode-symlink' => stroke(mark, 'M24 46 l14 -12 M38 34 h-7 M38 34 v7'),
      **BLANK_MIMETYPES.to_h { [it, ''] }
    }
  end

  # @rbs mark: String
  # @rbs path: String
  # @rbs width: Integer | Float
  # @rbs return: String
  def stroke(mark, path, width = 3) = %(<path d="#{path}" fill="none" stroke="#{mark}" stroke-width="#{width}"/>)

  # @rbs glyph: String
  # @rbs palette: Palette
  # @rbs return: String
  def folder(glyph, palette)
    svg(
      %(  <rect x="6.5" y="13" width="19" height="7.5" fill="#{palette.accent}"/>\n) +
      %(  <rect x="8" y="22" width="48" height="28" fill="#{palette.body}" ) +
      %(stroke="#{palette.outline}" stroke-width="3"/>\n),
      glyph
    )
  end

  # @rbs marks: String
  # @rbs palette: Palette
  # @rbs return: String
  def page(marks, palette)
    svg(
      %(  <path d="M15.5 9.5 h24 l9 9 v36 h-33 z" fill="#{palette.body}" ) +
      %(stroke="#{palette.outline}" stroke-width="3"/>\n) +
      %(  <path d="M39.5 9.5 l9 9 h-9 z" fill="#{palette.outline}"/>\n),
      marks
    )
  end

  # @rbs base: String
  # @rbs glyph: String
  # @rbs return: String
  def svg(base, glyph)
    detail = glyph.empty? ? '' : "  #{glyph}\n"
    "<!-- #{Dotfiles::Hotglass::HEADER} -->\n<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 64 64\">\n" \
      "#{base}#{detail}\n</svg>\n"
  end
end
