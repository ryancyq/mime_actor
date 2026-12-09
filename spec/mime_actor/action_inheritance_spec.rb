# frozen_string_literal: true

require "mime_actor"

require "action_controller"

RSpec.describe MimeActor::Action do
  let(:base_class) do
    Class.new(ActionController::Base).tap do |klazz|
      klazz.logger = nil
      klazz.include described_class
    end
  end
  let(:html_child) { Class.new(base_class) }
  let(:json_child) { Class.new(base_class) }

  def dispatch(controller_class, action, accept)
    env = { "REQUEST_METHOD" => "POST", "HTTP_ACCEPT" => accept }
    env["rack.input"] = "" if ActionPack.version < Gem::Version.new("7.1")
    request = ActionDispatch::Request.new(env)
    response = ActionDispatch::Response.new.tap { |res| res.request = request }
    controller_class.new.dispatch(action.to_s, request, response)
  end

  describe "act_on_action" do
    it "does not leak declarations between siblings" do
      html_child.act_on_action :create, format: :html, with: -> { head :ok }
      json_child.act_on_action :create, format: :json, with: -> { head :ok }

      expect { dispatch(html_child, :create, "application/json") }.to raise_error(ActionController::UnknownFormat)
      expect { dispatch(json_child, :create, "text/html") }.to raise_error(ActionController::UnknownFormat)
      expect { dispatch(base_class, :create, "text/html") }.to raise_error(AbstractController::ActionNotFound)
    end

    it "inherits the declarations of the parent and lets the child add formats" do
      base_class.act_on_action :create, format: :html, with: -> { render plain: "html" }
      html_child.act_on_action :create, format: :json, with: -> { render plain: "json" }

      expect(dispatch(html_child, :create, "text/html").last.body).to eq "html"
      expect(dispatch(html_child, :create, "application/json").last.body).to eq "json"
      expect(dispatch(json_child, :create, "text/html").last.body).to eq "html"
      expect { dispatch(base_class, :create, "application/json") }.to raise_error(ActionController::UnknownFormat)
    end

    it "lets the child replace an inherited format handler without changing the parent" do
      base_class.act_on_action :create, format: :html, with: -> { render plain: "parent" }
      html_child.act_on_action :create, format: :html, with: -> { render plain: "child" }

      expect(dispatch(html_child, :create, "text/html").last.body).to eq "child"
      expect(dispatch(base_class, :create, "text/html").last.body).to eq "parent"
    end
  end

  describe "rescue_act_from" do
    it "keeps inherited rescuers and gives local rescuers precedence" do
      base_class.rescue_act_from ArgumentError, with: -> { head :bad_request }
      base_class.define_method(:create) { raise ArgumentError }
      base_class.act_on_action :create, format: :html
      html_child.rescue_act_from ArgumentError, with: -> { head :conflict }

      expect(dispatch(base_class, :create, "text/html").first).to eq 400
      expect(dispatch(html_child, :create, "text/html").first).to eq 409
      expect(dispatch(json_child, :create, "text/html").first).to eq 400
    end
  end

  describe "action declared on both parent and child" do
    let(:events) { [] }

    before do
      recorded = events
      base_class.act_before { recorded << "act_before:#{act_action}/#{act_format}" }
      base_class.act_on_action :create, format: :html
      base_class.define_method(:create) do
        recorded << "body"
        head :ok
      end
      html_child.act_on_action :create, format: %i[html json]
    end

    it "runs the scene once" do
      expect(dispatch(html_child, :create, "application/json").first).to eq 200
      expect(events).to eq ["act_before:create/json", "body"]
    end

    it "keeps the parent scene unchanged" do
      expect { dispatch(base_class, :create, "application/json") }.to raise_error(ActionController::UnknownFormat)
      expect(events).to be_empty
    end
  end

  describe "action overridden by the child" do
    before do
      base_class.act_on_action :create, format: :html
      base_class.define_method(:create) { head :ok }
      json_child.define_method(:create) { head :accepted }
    end

    it "keeps the scene of the parent" do
      expect(dispatch(json_child, :create, "text/html").first).to eq 202
      expect { dispatch(json_child, :create, "application/json") }.to raise_error(ActionController::UnknownFormat)
    end
  end

  describe "action re-declared by the child" do
    it "keeps the method of the parent" do
      base_class.define_method(:create) { head :accepted }
      json_child.act_on_action :create, format: :json

      expect(dispatch(json_child, :create, "application/json").first).to eq 202
    end
  end

  describe "child calling super into an action with only handlers" do
    before do
      base_class.act_on_action :create, format: :html, with: -> { head :ok }
      json_child.act_on_action :create, format: :json
      json_child.define_method(:create) { super() }
    end

    it "raises #{AbstractController::ActionNotFound}" do
      expect(dispatch(json_child, :create, "text/html").first).to eq 200
      expect { dispatch(json_child, :create, "application/json") }.to raise_error(AbstractController::ActionNotFound)
    end
  end
end
