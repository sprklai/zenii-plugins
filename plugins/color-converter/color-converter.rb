#!/usr/bin/env ruby
require 'json'

CSS_COLORS = {
  'aliceblue' => [240,248,255], 'aqua' => [0,255,255], 'black' => [0,0,0],
  'blue' => [0,0,255], 'brown' => [165,42,42], 'coral' => [255,127,80],
  'cornflowerblue' => [100,149,237], 'crimson' => [220,20,60], 'cyan' => [0,255,255],
  'darkblue' => [0,0,139], 'darkgreen' => [0,100,0], 'darkred' => [139,0,0],
  'fuchsia' => [255,0,255], 'gold' => [255,215,0], 'gray' => [128,128,128],
  'green' => [0,128,0], 'indigo' => [75,0,130], 'ivory' => [255,255,240],
  'khaki' => [240,230,140], 'lavender' => [230,230,250], 'lime' => [0,255,0],
  'magenta' => [255,0,255], 'maroon' => [128,0,0], 'navy' => [0,0,128],
  'olive' => [128,128,0], 'orange' => [255,165,0], 'orchid' => [218,112,214],
  'pink' => [255,192,203], 'plum' => [221,160,221], 'purple' => [128,0,128],
  'red' => [255,0,0], 'salmon' => [250,128,114], 'silver' => [192,192,192],
  'skyblue' => [135,206,235], 'teal' => [0,128,128], 'tomato' => [255,99,71],
  'turquoise' => [64,224,208], 'violet' => [238,130,238], 'white' => [255,255,255],
  'yellow' => [255,255,0]
}

def rgb_to_hsl(r, g, b)
  r /= 255.0; g /= 255.0; b /= 255.0
  max = [r, g, b].max; min = [r, g, b].min
  l = (max + min) / 2.0

  if max == min
    h = s = 0.0
  else
    d = max - min
    s = l > 0.5 ? d / (2.0 - max - min) : d / (max + min)
    h = case max
        when r then ((g - b) / d + (g < b ? 6 : 0)) / 6.0
        when g then ((b - r) / d + 2) / 6.0
        when b then ((r - g) / d + 4) / 6.0
        end
  end
  [(h * 360).round, (s * 100).round, (l * 100).round]
end

def hsl_to_rgb(h, s, l)
  h /= 360.0; s /= 100.0; l /= 100.0
  if s == 0
    r = g = b = l
  else
    q = l < 0.5 ? l * (1 + s) : l + s - l * s
    p = 2 * l - q
    r = hue_to_rgb(p, q, h + 1/3.0)
    g = hue_to_rgb(p, q, h)
    b = hue_to_rgb(p, q, h - 1/3.0)
  end
  [(r * 255).round, (g * 255).round, (b * 255).round]
end

def hue_to_rgb(p, q, t)
  t += 1.0 if t < 0
  t -= 1.0 if t > 1
  return p + (q - p) * 6 * t if t < 1/6.0
  return q if t < 1/2.0
  return p + (q - p) * (2/3.0 - t) * 6 if t < 2/3.0
  p
end

def parse_color(input)
  s = input.strip

  # CSS named color
  if CSS_COLORS.key?(s.downcase)
    return CSS_COLORS[s.downcase]
  end

  # Hex: #RGB or #RRGGBB
  if s.match?(/\A#?[0-9a-fA-F]{3}\z/)
    hex = s.sub('#', '')
    return [hex[0]*2, hex[1]*2, hex[2]*2].map { |c| c.to_i(16) }
  end
  if s.match?(/\A#?[0-9a-fA-F]{6}\z/)
    hex = s.sub('#', '')
    return [hex[0..1], hex[2..3], hex[4..5]].map { |c| c.to_i(16) }
  end

  # rgb(R, G, B)
  if m = s.match(/\Argb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)\z/i)
    return [m[1].to_i, m[2].to_i, m[3].to_i]
  end

  # hsl(H, S%, L%)
  if m = s.match(/\Ahsl\(\s*(\d+)\s*,\s*(\d+)%?\s*,\s*(\d+)%?\s*\)\z/i)
    return hsl_to_rgb(m[1].to_i, m[2].to_i, m[3].to_i)
  end

  nil
end

def closest_css_name(r, g, b)
  best_name = nil
  best_dist = Float::INFINITY
  CSS_COLORS.each do |name, (cr, cg, cb)|
    dist = (r - cr)**2 + (g - cg)**2 + (b - cb)**2
    if dist < best_dist
      best_dist = dist
      best_name = name
    end
  end
  best_name
end

def rgb_to_hex(r, g, b)
  '#%02X%02X%02X' % [r, g, b]
end

def handle_info
  {
    name: 'color-converter',
    description: 'Convert colors between hex, RGB, HSL, and CSS named colors',
    version: '1.0.0',
    parameters_schema: {
      type: 'object',
      properties: {
        action: {
          type: 'string',
          enum: ['convert', 'palette'],
          description: "convert: convert a color to all formats. palette: generate complementary/analogous colors"
        },
        color: {
          type: 'string',
          description: "Input color (hex: '#FF5733', rgb: 'rgb(255,87,51)', hsl: 'hsl(11,100%,60%)', or CSS name: 'coral')"
        },
        palette_type: {
          type: 'string',
          enum: ['complementary', 'analogous', 'triadic', 'split-complementary'],
          description: 'Type of color palette to generate (for palette action)'
        }
      },
      required: ['action', 'color']
    }
  }
end

def handle_execute(params)
  action = params['action']
  color_input = params['color'] || ''
  palette_type = params['palette_type'] || 'complementary'

  rgb = parse_color(color_input)
  unless rgb
    return { output: "Error: could not parse color '#{color_input}'", success: false, metadata: nil }
  end

  r, g, b = rgb
  r = [[r, 0].max, 255].min
  g = [[g, 0].max, 255].min
  b = [[b, 0].max, 255].min

  if action == 'convert'
    hex = rgb_to_hex(r, g, b)
    h, s, l = rgb_to_hsl(r, g, b)
    css = closest_css_name(r, g, b)
    output = "Hex: #{hex}\nRGB: rgb(#{r}, #{g}, #{b})\nHSL: hsl(#{h}, #{s}%, #{l}%)\nCSS: #{css} (closest match)"
    metadata = { hex: hex, rgb: [r, g, b], hsl: [h, s, l], css_name: css }
    return { output: output, success: true, metadata: metadata }
  end

  if action == 'palette'
    h, s, l = rgb_to_hsl(r, g, b)
    hex_base = rgb_to_hex(r, g, b)

    offsets = case palette_type
              when 'complementary' then [180]
              when 'analogous' then [-30, 30]
              when 'triadic' then [120, 240]
              when 'split-complementary' then [150, 210]
              else [180]
              end

    lines = ["#{palette_type.capitalize} palette for #{hex_base}:"]
    lines << "  Base: #{hex_base} - rgb(#{r}, #{g}, #{b})"
    colors = [hex_base]

    offsets.each do |offset|
      new_h = (h + offset) % 360
      nr, ng, nb = hsl_to_rgb(new_h, s, l)
      hex = rgb_to_hex(nr, ng, nb)
      colors << hex
      label = case offset
              when 180 then 'Complementary'
              when -30 then 'Analogous -30'
              when 30 then 'Analogous +30'
              when 120 then 'Triadic +120'
              when 240 then 'Triadic +240'
              when 150 then 'Split-comp +150'
              when 210 then 'Split-comp +210'
              else "Offset #{offset}"
              end
      lines << "  #{label}: #{hex} - rgb(#{nr}, #{ng}, #{nb})"
    end

    return { output: lines.join("\n"), success: true, metadata: { base: hex_base, colors: colors } }
  end

  { output: "Error: unknown action '#{action}'", success: false, metadata: nil }
end

$stdin.each_line do |line|
  line = line.strip
  next if line.empty?

  begin
    request = JSON.parse(line)
  rescue JSON::ParserError
    next
  end

  method_name = request['method']
  id = request['id']

  case method_name
  when 'info'
    result = handle_info
    puts JSON.generate({ jsonrpc: '2.0', result: result, id: id })
  when 'execute'
    result = handle_execute(request['params'] || {})
    puts JSON.generate({ jsonrpc: '2.0', result: result, id: id })
  when 'shutdown'
    puts JSON.generate({ jsonrpc: '2.0', result: nil, id: id })
    $stdout.flush
    exit(0)
  else
    puts JSON.generate({ jsonrpc: '2.0', error: { code: -32601, message: 'Method not found' }, id: id })
  end
  $stdout.flush
end
