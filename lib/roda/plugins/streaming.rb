# frozen-string-literal: true

#
class Roda
  module RodaPlugins
    # The streaming plugin adds support for streaming responses
    # from roda using the +stream+ method:
    #
    #   plugin :streaming
    #
    #   route do |r|
    #     stream do |out|
    #       ['a', 'b', 'c'].each{|v| out << v; sleep 1}
    #     end
    #   end
    #
    # In order for streaming to work, all webservers or proxies used in
    # front of the Roda app must not buffer responses.
    #
    # The stream method takes the following keyword arguments:
    #
    # +callback+ :: A callback proc to call when the connection is closed.
    # +loop+ :: Whether to call the stream block continuously until the connection is closed.
    # +async+ :: Whether to call the stream block in a separate thread (default: +false+).
    # +queue+ :: A queue object to use for asynchronous streaming (default: <tt>SizedQueue.new(10)</tt>).
    #
    # If the +loop+ argument is used, you can override the
    # +handle_stream_error+ method to change how exceptions
    # are handled during streaming. This method is passed the
    # exception and the stream.  By default, this method
    # reraises the exception, but you can choose to output
    # the an error message to the stream, before raising:
    #
    #   def handle_stream_error(e, out)
    #     out << 'ERROR!'
    #     raise e
    #   end
    #
    # or you can ignore errors completely while streaming:
    #
    #   def handle_stream_error(e, out)
    #   end
    #
    # or handle the errors in some other way.
    module Streaming
      # Class of the response body in case you use #stream.
      class Stream
        include Enumerable

        # Handle streaming options, see Streaming for details.
        def initialize(callback: nil, &block)
          @block = block
          @out = nil
          @callback = callback
          @closed = false
        end

        # Add output to the streaming response body. Returns number of bytes written.
        def write(data)
          data = data.to_s
          @out.call(data)
          data.bytesize
        end

        # Add output to the streaming response body. Returns self.
        def <<(data)
          write(data)
          self
        end

        # If not already closed, close the connection, and call
        # any callbacks.
        def close
          return if closed?
          @closed = true
          @callback.call if @callback
        end

        # Whether the connection has already been closed.
        def closed?
          @closed
        end

        # Yield values to the block as they are passed in via #<<.
        def each(&out)
          @out = out
          @block.call(self)
        ensure
          close
        end
      end

      # Class of the response body if you use #stream with <tt>async: true</tt>.
      # Uses a separate thread that pushes streaming results to a queue, so that
      # data can be streamed to clients while it is being prepared by the application.
      class AsyncStream
        include Enumerable

        # Handle streaming options, see Streaming for details.
        def initialize(callback: nil, queue: nil, &block)
          @stream = Stream_.new(&block)
          @queue = queue || SizedQueue.new(10) # have some default backpressure
          @thread = Thread.new { enqueue_chunks }
          @callback = callback
          @closed = false
        end

        # Continue streaming data until the stream is finished.
        def each(&out)
          dequeue_chunks(&out)
          @thread.join
        ensure
          close
        end

        # If not already closed, stop streaming, and call any callbacks.
        def close
          return if @closed
          @closed = true
          @queue.close # terminate the producer thread
          @stream.close
          @callback.call if @callback
        end

        private

        # Push each streaming chunk onto the queue.
        def enqueue_chunks
          @stream.each do |chunk|
            @queue.push(chunk)
          end
        rescue ClosedQueueError
          # connection was closed
        ensure
          @queue.close
        end

        # Pop each streaming chunk from the queue and yield it.
        def dequeue_chunks
          while chunk = @queue.pop
            yield chunk
          end
        end
      end

      Stream_ = Stream
      private_constant :Stream_
      RodaPlugins.deprecate_constant(self, :Stream)

      AsyncStream_ = AsyncStream
      private_constant :AsyncStream_
      RodaPlugins.deprecate_constant(self, :AsyncStream)

      module InstanceMethods
        # Immediately return a streaming response using the current response
        # status and headers, calling the block to get the streaming response.
        # See Streaming for details.
        def stream(opts=(no_positional_opts = true; OPTS),
            loop: opts[:loop],
            async: opts[:async],
            callback: opts[:callback],
            queue: opts[:queue],
            **kw, &block)
          RodaPlugins.check_keywords(__callee__, no_positional_opts, opts, kw)

          if loop
            block = proc do |out|
              until out.closed?
                begin
                  yield(out)
                rescue => e
                  handle_stream_error(e, out)
                end
              end
            end
          end

          stream = if async && RUBY_VERSION >= '2.3'
            AsyncStream_.new(callback: callback, queue: queue, &block)
          else
            Stream_.new(callback: callback, &block)
          end

          throw :halt, @_response.finish_with_body(stream)
        end

        # Handle exceptions raised while streaming when using :loop
        def handle_stream_error(e, out)
          raise e
        end
      end
    end

    register_plugin(:streaming, Streaming)
  end
end
