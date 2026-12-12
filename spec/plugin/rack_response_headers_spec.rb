require_relative "../spec_helper"

describe "rack_response_headers plugin" do 
  it "uses Rack::Headers for response headers" do
    app(:rack_response_headers) do |r|
      response.headers['UP'] = 'U'
      response.headers['down'] = 'd'
    end

    req[1].must_be_instance_of Rack::Headers
    header('up').must_equal 'U'
    header('UP').must_equal 'U'
    header('down').must_equal 'd'
    header('DOWN').must_equal 'd'
  end
end if Rack.release >= '3' && !ENV['PLAIN_HASH_RESPONSE_HEADERS']
