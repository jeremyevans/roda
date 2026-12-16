# frozen-string-literal: true

#
class Roda
  module RodaPlugins
    # The run_handler plugin allows +r.run+ to take a block, which is yielded 
    # the rack response array, before it returns it as a response.
    #
    # Additionally, +r.run+ also accepts a # <tt>not_found: :pass</tt> keyword
    # argument to keep routing normally if the rack app returns a 404 response.
    #
    #   plugin :run_handler
    #
    #   route do |r|
    #     r.on 'a' do
    #       # Keep running code if RackAppFoo doesn't return a result
    #       r.run RackAppFoo, not_found: :pass
    #
    #       # Change response status codes before returning.
    #       r.run(RackAppBar) do |response|
    #         response[0] = 200 if response[0] == 201
    #       end
    #     end
    #   end
    module RunHandler
      module RequestMethods
        # If a block is given, yield the rack response array to it.  The response can
        # be modified before it is returned by the current app.
        # 
        # If the <tt>not_found: :pass</tt> option is given, and the rack response
        # returned by the app is a 404 response, do not return the response, continue
        # routing normally.
        def run(app, opts=(no_positional_opts = true; OPTS), not_found: opts[:not_found], **kw)
          RodaPlugins.check_keywords(__callee__, no_positional_opts, opts, kw)

          res = catch(:halt){super(app)}
          yield res if defined?(yield)
          if not_found == :pass && res[0] == 404
            body = res[2]
            body.close if body.respond_to?(:close)
            nil
          else
            throw(:halt, res)
          end
        end
      end
    end

    register_plugin(:run_handler, RunHandler)
  end
end
