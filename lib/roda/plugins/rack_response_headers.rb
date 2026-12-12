# frozen-string-literal: true

#
class Roda
  module RodaPlugins
    # The rack_response_headers plugin will make Roda
    # use Rack::Headers as the class for response headers.  This is
    # default behavior in Roda 3, but in Roda 4, Roda will use a plain
    # hash for response headers by default. If you know you want to
    # use Rack::Headers even in Roda 4, you can use this plugin to
    # ensure the behavior doesn't change after the upgrade.
    module RackResponseHeaders
      # RODA4: uncomment
      #class ResponseMethods
        # Use Rack::Headers as the class for headers, instead of a
        # plain hash.
        #def _initialize_headers
        #  Rack::Headers.new
        #end
      #end
    end

    register_plugin(:rack_response_headers, RackResponseHeaders)
  end
end
