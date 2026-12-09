# frozen_string_literal: true

require "mime_actor"

RSpec.describe MimeActor::Scene do
  include_context "with a mime_actor controller"

  describe "#act_on_action" do
    it "responds to each declared action and format" do
      klazz.act_on_action :index, :show, format: %i[html json], with: lambda {
        render plain: "#{action_name} #{act_format}"
      }

      expect(dispatch(klazz, :index, :html).last.body).to eq "index html"
      expect(dispatch(klazz, :show, :json).last.body).to eq "show json"
      expect(klazz.action_methods).to include("index", "show")
    end

    it "accepts an array of actions" do
      klazz.act_on_action %i[index show], format: :html, with: -> { render plain: action_name }

      expect(dispatch(klazz, :index).last.body).to eq "index"
      expect(dispatch(klazz, :show).last.body).to eq "show"
    end

    it "responds with the block" do
      klazz.act_on_action(:show, format: :html) { render plain: "block" }

      expect(dispatch(klazz, :show).last.body).to eq "block"
    end

    it "merges the formats declared across calls" do
      klazz.act_on_action :create, format: :html, with: -> { render plain: "html" }
      klazz.act_on_action :create, format: :json, with: -> { render plain: "json" }

      expect(dispatch(klazz, :create, :html).last.body).to eq "html"
      expect(dispatch(klazz, :create, :json).last.body).to eq "json"
    end

    it "replaces the handler of a format declared again" do
      klazz.act_on_action :create, format: :html, with: -> { render plain: "first" }
      klazz.act_on_action :create, format: :html, with: -> { render plain: "second" }

      expect(dispatch(klazz, :create).last.body).to eq "second"
    end

    it "calls the action method of the parent class" do
      parent = Class.new(ActionController::Base) { define_method(:show) { render plain: "parent" } }
      child = Class.new(parent) { include MimeActor::Action }
      child.act_on_action :show, format: :html

      expect(dispatch(child, :show).last.body).to eq "parent"
    end

    it "accepts a format registered after the inclusion" do
      klazz # include before the MIME type exists
      Mime::Type.register "application/x-mime-actor-late", :mime_actor_late
      klazz.act_on_action :create, format: :mime_actor_late, with: -> { head :accepted }

      expect(dispatch(klazz, :create, :mime_actor_late).first).to eq 202
    ensure
      Mime::Type.unregister :mime_actor_late
    end

    {
      "without an action"               => -> { act_on_action format: :html },
      "with an invalid action"          => -> { act_on_action "create", format: :html },
      "without a format"                => -> { act_on_action :create, format: nil },
      "with an unsupported format"      => -> { act_on_action :create, format: :unknown },
      "with an invalid handler"         => -> { act_on_action :create, format: :html, with: "handler" },
      "with both a handler and a block" => -> { act_on_action(:create, format: :html, with: -> {}) { nil } }
    }.each do |description, declaration|
      it "rejects a declaration #{description}" do
        expect { klazz.instance_exec(&declaration) }.to raise_error(ArgumentError)
        expect { dispatch(klazz, :create) }.to raise_error(AbstractController::ActionNotFound)
      end
    end
  end
end
