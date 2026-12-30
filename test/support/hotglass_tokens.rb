# frozen_string_literal: true

module HotglassTokens
  extend self

  def tokens(minimum: 4.5)
    {
      'accent' => { 'base' => 'FF52AB', 'deep' => 'C40869', 'soft' => 0.16 },
      'status' => { 'red' => 'FF6A4D', 'yellow' => 'FFC44D', 'green' => '3DE383', 'blue' => '4FA8FF' },
      'text' => { 'primary' => 0.94, 'secondary' => 0.68, 'tertiary' => 0.46 },
      'fill' => { 'subtle' => 0.04, 'hover' => 0.08, 'active' => 0.12, 'control' => 0.18 },
      'edge' => { 'hairline' => 0.08, 'default' => 0.14, 'strong' => 0.32, 'highlight' => 0.10 },
      'surface' => { 'window' => 0.78 },
      'raise' => { 'raise_1' => 0.14, 'raise_2' => 0.09, 'raise_3' => 0.05 },
      'type' => {
        'ui' => 'Adwaita Sans', 'glyphs' => 'Nerd Propo', 'mono' => 'Nerd Mono', 'mono_size' => 13,
        'scale' => { 'title' => [17, 600, -0.01], 'body' => [14, 400, 0] }
      },
      'space' => [4, 8, 12],
      'grid' => 12,
      'shape' => { 'mark' => 2, 'bar_mark' => 3, 'edge' => 1 },
      'motion' => {
        'fast' => 120, 'base' => 200, 'exit' => 150, 'slow' => 320,
        'enter_curve' => [0.2, 0, 0, 1], 'exit_curve' => [0.4, 0, 1, 1]
      },
      'elevation' => { 'window' => { 'shadow' => [0, 4, 12, 0.5], 'dim_inactive' => 0.1, 'fade' => 0.9 } },
      'blur' => { 'size' => 8, 'passes' => 2 },
      'check' => {
        'backdrops' => { 'black' => '000000', 'white' => 'FFFFFF' },
        'surfaces' => { 'window' => %w[black white] },
        'fade' => %w[black],
        'minimum' => { 'primary' => minimum, 'secondary' => 4.5, 'tertiary' => 3.0, 'accent' => 3.0 }
      }
    }
  end

  def colors = Dotfiles::Hotglass::Colors.table(tokens)
end
