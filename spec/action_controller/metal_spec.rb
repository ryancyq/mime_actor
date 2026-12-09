# frozen_string_literal: true

require "mime_actor"

require "action_controller"

RSpec.describe ActionController::Metal do
  let(:controller_class) { Class.new(described_class).include(MimeActor::Action) }
  let(:controller) { controller_class.new }

  let(:dispatch) do
    action_request = ActionDispatch::Request.new(env)
    action_response = ActionDispatch::Response.new.tap { |res| res.request = action_request }
    controller.dispatch(act_action.to_s, action_request, action_response)
  end
  let(:env) do
    {
      "REQUEST_METHOD" => "POST",
      "HTTP_ACCEPT"    => "application/json,application/xml"
    }
  end
  let(:act_action) { :new }

  before do
    env["rack.input"] = "" if ActionPack.version < Gem::Version.new("7.1")
  end

  describe "when actor method is defined" do
    before do
      controller_class.act_on_action act_action, format: :json
      controller_class.define_method(act_action) { self.response_body = "my actor" }
    end

    it "calls the actor method" do
      expect(controller_class.action_methods).to include(act_action.to_s)
      expect(dispatch.last.body).to eq "my actor"
    end
  end

  describe "when actor method is undefined" do
    before do
      controller_class.act_on_action act_action, format: :json
    end

    it "raises #{AbstractController::ActionNotFound}" do
      expect { dispatch }.to raise_error(
        AbstractController::ActionNotFound,
        "The action 'new' has no method, template or format handler for #{controller_class.name}"
      ) { |ex| expect([ex.controller, ex.action]).to eq [controller, "new"] }
    end
  end
end
