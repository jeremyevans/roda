# frozen-string-literal: true

#
class Roda
  module RodaPlugins
    # The strip_path_prefix plugin makes Roda strip a given prefix off internal absolute paths,
    # turning them to relative paths.  Roda by default stores internal paths as absolute paths.
    # The main reason to use this plugin is when the internal absolute path could change at
    # runtime, either due to a symlink change or chroot call, or you really want to use
    # relative paths instead of absolute paths.
    # 
    # Examples:
    #
    #   plugin :strip_path_prefix # Defaults to Dir.pwd
    #   plugin :strip_path_prefix, File.dirname(Dir.pwd)
    module StripPathPrefix
      # Set the regexp to use when stripping prefixes from internal paths.
      def self.configure(app, prefix=Dir.pwd)
        prefix += '/' unless prefix.end_with?("/")
        app.opts[:strip_path_prefix_string] = prefix
        app.opts[:strip_path_prefix] = /\A#{Regexp.escape(prefix)}/ # RODA4: remove
      end

      module ClassMethods
        RodaPlugins.opt_attr_reader(self, :strip_path_prefix_string, name: :strip_path_prefix)

        def strip_path_prefix_regexp
          RodaPlugins.warn("strip_path_prefix_regexp is deprecated and will be removed in Roda 4.")
          @opt_strip_path_prefix
        end

        # Strip the path prefix from the given path if it starts with the prefix.
        def expand_path(path, root=app_root)
          path = super
          prefix = strip_path_prefix
          path[0, prefix.size] = "" if path.start_with?(prefix) # RODA4: use delete_prefix!
          path
        end
      end
    end

    register_plugin(:strip_path_prefix, StripPathPrefix)
  end
end
