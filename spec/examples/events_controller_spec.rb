# frozen_string_literal: true

require_relative "events_controller"
require "action_dispatch/http/mime_type"

RSpec.describe EventsController do
  let(:controller) { described_class }
  let(:dispatch) { controller.dispatch(action_name, action_request, action_response) }
  let(:env) do
    {
      "HTTP_HOST"      => "example.org",
      "REQUEST_METHOD" => request_method,
      "HTTP_ACCEPT"    => request_accept,
      "QUERY_STRING"   => request_params
    }
  end
  let(:action_request) { ActionDispatch::Request.new(env) }
  let(:action_response) { ActionDispatch::Response.new.tap { |res| res.request = action_request } }
  let(:stub_logger) { instance_double(ActiveSupport::Logger) }

  before do
    described_class.config.logger = stub_logger
    env["rack.input"] = "" if ActionPack.version < Gem::Version.new("7.1")
  end

  {
    "index"  => { respond: %i[html json], method: "GET" },
    "show"   => { respond: %i[html json], method: "GET", params: "event_id=1" },
    "update" => { respond: %i[html json], method: "POST", params: "event_id=1", status: { html: 302 } }
  }.each do |action, options|
    describe "##{action}" do
      let(:action_name) { action }
      let(:request_method) { options[:method] }
      let(:request_params) { options[:params] }

      options[:respond].each do |mime|
        context "with #{mime}" do
          let(:request_accept) { Mime[mime] }

          it "responds" do
            dispatch
            expect(action_response.status).to eq(options.dig(:status, mime) || 200)
            expect(action_response.media_type).to eq Mime[mime].to_s
            expect(action_response.body).to include(action) unless action_response.redirect?
          end
        end
      end
    end
  end

  describe "#show" do
    let(:action_name) { "show" }
    let(:request_method) { "GET" }

    context "with non existed event_id" do
      let(:request_params) { "event_id=100" }

      context "with json" do
        let(:request_accept) { Mime[:json] }

        it "responds bad request" do
          dispatch
          expect(action_response.status).to eq 400
          expect(action_response.media_type).to eq Mime[:json].to_s
          expect(action_response.body).to include("error")
        end
      end

      context "with html" do
        let(:request_accept) { Mime[:html] }

        it "redirects to the events" do
          dispatch
          expect(action_response.status).to eq 302
          expect(action_response.location).to end_with "/events"
        end
      end
    end
  end
end
