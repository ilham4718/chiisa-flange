# encoding: UTF-8
# Chiisa Flange - loader extension untuk SketchUp.
# Pasang berkas ini + folder chiisa_flange ke folder Plugins.

require 'sketchup.rb'
require 'extensions.rb'

module Chiisa
  module Flange
    PLUGIN_ROOT = File.dirname(__FILE__) unless defined?(PLUGIN_ROOT)

    unless file_loaded?(__FILE__)
      ext = SketchupExtension.new(
        'Chiisa Flange',
        File.join(PLUGIN_ROOT, 'chiisa_flange', 'main.rb')
      )
      ext.description = 'Generator flange DIN PN10/PN16: slip-on plate, ' \
                        'blind, dan welded neck. Satuan mm.'
      ext.version = '0.1.10'
      ext.creator = 'Chiisa'
      ext.copyright = '2026'
      Sketchup.register_extension(ext, true)
      file_loaded(__FILE__)
    end
  end
end
