# frozen-string-literal: true

#
class Roda
  module RodaPlugins
    # The run_append_slash plugin makes +r.run+ use +/+ as the +PATH_INFO+
    # when calling the rack application if +PATH_INFO+ would be empty.
    # Example:
    #
    #   route do |r|
    #     r.on "a" do
    #       r.run App
    #     end
    #   end
    #
    #   # without run_append_slash: 
    #   # GET /a => App gets "" as PATH_INFO
    #   # GET /a/ => App gets "/" as PATH_INFO
    #
    #   # with run_append_slash: 
    #   # GET /a => App gets "/" as PATH_INFO
    #   # GET /a/ => App gets "/" as PATH_INFO
    module RunAppendSlash
      # Set plugin specific options.  Arguments:
      # +use_redirects+ :: Whether to issue a redirect to the path with the slash
      #                    appended, instead of calling the app directly with the
      #                    trailing slash. Note that if the current path starts
      #                    with +//+, it will call the app directly instead of
      #                    redirecting.
      def self.configure(app, opts=(no_positional_opts = true; OPTS), use_redirects: opts.fetch(:use_redirects, false), **kw)
        RodaPlugins.check_keywords("the run_append_slash plugin", no_positional_opts, opts, kw)
        app.opts[:run_append_slash_redirect] = use_redirects
      end

      module ClassMethods
        RodaPlugins.opt_attr_reader(self, :run_append_slash_redirect, name: :run_append_slash_redirect?)
      end

      module RequestMethods
        # Calls the given rack app. If the path matches the root of the app but
        # does not contain a trailing slash, a trailing slash is appended to the
        # path internally, or a redirect is issued when configured with
        # <tt>use_redirects: true</tt>. If the path starts with +//+,
        # the redirect approach will not be used.
        def run(*)
          if @remaining_path.empty?
            if roda_class.run_append_slash_redirect? && !(path = self.path).start_with?('//') && !path.start_with?('/\\')
              query = query_string
              redirect(query.empty? ? "#{path}/" : "#{path}/?#{query}", 307)
            else
              @remaining_path += '/'
            end
          end
          super
        end
        ruby2_keywords(:run) if respond_to?(:ruby2_keywords, true) # simplecov:disable
      end
    end

    register_plugin(:run_append_slash, RunAppendSlash)
  end
end
