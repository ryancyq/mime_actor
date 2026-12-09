# frozen_string_literal: true

require "mime_actor"

RSpec.describe MimeActor::Rescue do
  include_context "with a mime_actor controller"

  describe "#rescue_act_from" do
    it "accepts error classes, modules and class names" do
      expect do
        klazz.rescue_act_from StandardError, Comparable, "ArgumentError", action: :create, format: :html, with: :handle
      end.not_to raise_error
    end

    {
      "without an error"                => -> { rescue_act_from with: :handle },
      "with an invalid error"           => -> { rescue_act_from 100, with: :handle },
      "with an invalid action"          => -> { rescue_act_from StandardError, action: "create", with: :handle },
      "with an unsupported format"      => -> { rescue_act_from StandardError, format: :unknown, with: :handle },
      "without a handler"               => -> { rescue_act_from StandardError },
      "with an invalid handler"         => -> { rescue_act_from StandardError, with: "handle" },
      "with both a handler and a block" => -> { rescue_act_from(StandardError, with: :handle) { nil } }
    }.each do |description, declaration|
      it "rejects a declaration #{description}" do
        expect { klazz.instance_exec(&declaration) }.to raise_error(ArgumentError)
      end
    end
  end

  describe "rescuing an act" do
    let(:error) { RuntimeError.new("my error") }

    before do
      raised = error
      klazz.act_on_action :create, :index, format: %i[html json], with: -> { raise raised }
    end

    def body_of(action = :create, format = :html)
      dispatch(klazz, action, format).last.body
    end

    it "raises the error without a handler" do
      expect { dispatch(klazz, :create) }.to raise_error(RuntimeError, "my error")
    end

    it "raises the error without a matching handler" do
      klazz.rescue_act_from ArgumentError, NameError, with: -> { render plain: "rescued" }
      klazz.rescue_act_from "UndefinedError", with: -> { render plain: "rescued" }

      expect { dispatch(klazz, :create) }.to raise_error(RuntimeError, "my error")
    end

    it "rescues with the handler method, passing the error" do
      klazz.rescue_act_from RuntimeError, with: :handle
      klazz.define_method(:handle) { |ex| render plain: "method #{ex.message}" }

      expect(body_of).to eq "method my error"
    end

    it "rescues with the proc or lambda, passing the error" do
      klazz.rescue_act_from RuntimeError, format: :html, with: proc { |ex| render plain: "proc #{ex.message}" }
      klazz.rescue_act_from RuntimeError, format: :json, with: ->(ex) { render plain: "lambda #{ex.message}" }

      expect(body_of(:create, :html)).to eq "proc my error"
      expect(body_of(:create, :json)).to eq "lambda my error"
    end

    it "rescues with the block" do
      klazz.rescue_act_from(RuntimeError) { |ex| render plain: "block #{ex.message}" }

      expect(body_of).to eq "block my error"
    end

    {
      "the class"                  => [RuntimeError, RuntimeError],
      "a parent class"             => [StandardError, RuntimeError],
      "the class name"             => ["RuntimeError", RuntimeError],
      "the class name with module" => ["MimeActor::Error", MimeActor::Error]
    }.each do |description, (rescuee, error_class)|
      it "rescues an error matching #{description}" do
        klazz.act_on_action :show, format: :html, with: -> { raise error_class }
        klazz.rescue_act_from rescuee, with: -> { render plain: "rescued" }

        expect(body_of(:show)).to eq "rescued"
      end
    end

    it "rescues an error of an anonymous class" do
      anonymous = Class.new(StandardError)
      raised = anonymous.new
      klazz.act_on_action :show, format: :html, with: -> { raise raised }
      klazz.rescue_act_from anonymous, with: -> { render plain: "rescued" }

      expect(body_of(:show)).to eq "rescued"
    end

    it "rescues an error named after a constant of the controller" do
      klazz.const_set(:LocalError, Class.new(StandardError))
      klazz.act_on_action :show, format: :html, with: -> { raise self.class::LocalError }
      klazz.rescue_act_from "LocalError", with: -> { render plain: "local" }

      expect(body_of(:show)).to eq "local"
    end

    it "rescues the cause of an error without a matching handler" do
      klazz.act_on_action :show, format: :html, with: lambda {
        begin
          raise "the cause"
        rescue StandardError
          raise ArgumentError, "re-raised"
        end
      }
      klazz.rescue_act_from RuntimeError, with: ->(ex) { render plain: ex.message }

      expect(body_of(:show)).to eq "the cause"
    end

    it "rescues with the handler of the error class" do
      klazz.rescue_act_from RuntimeError, with: -> { render plain: "runtime" }
      klazz.rescue_act_from ArgumentError, with: -> { render plain: "argument" }

      expect(body_of).to eq "runtime"
    end

    it "rescues with the handler of the action" do
      klazz.rescue_act_from RuntimeError, action: :create, with: -> { render plain: "create" }
      klazz.rescue_act_from RuntimeError, action: :index, with: -> { render plain: "index" }

      expect(body_of(:create)).to eq "create"
      expect(body_of(:index)).to eq "index"
    end

    it "rescues with the handler of the format" do
      klazz.rescue_act_from RuntimeError, format: :xml, with: -> { render plain: "xml" }
      klazz.rescue_act_from RuntimeError, format: :json, with: -> { render plain: "json" }
      klazz.rescue_act_from RuntimeError, format: :html, with: -> { render plain: "html" }

      expect(body_of(:create, :json)).to eq "json"
      expect(body_of(:create, :html)).to eq "html"
    end

    it "rescues with the handler of the action and format, else the handler without filters" do
      klazz.rescue_act_from StandardError, with: -> { render plain: "fallback" }
      klazz.rescue_act_from RuntimeError, action: :create, format: :json, with: -> { render plain: "create json" }
      klazz.rescue_act_from RuntimeError, format: :html, action: :index, with: -> { render plain: "index html" }

      expect(body_of(:create, :json)).to eq "create json"
      expect(body_of(:index, :json)).to eq "fallback"
    end

    it "rescues with the handler declared last" do
      klazz.rescue_act_from RuntimeError, with: -> { render plain: "first" }
      klazz.rescue_act_from RuntimeError, with: -> { render plain: "last" }

      expect(body_of).to eq "last"
    end
  end

  context "when the act callbacks raise" do
    let(:events) { [] }

    before do
      recorded = events
      klazz.rescue_act_from ArgumentError, with: ->(e) { recorded << "rescued #{e.message}" }
      klazz.act_on_action :create, format: :html, with: -> { recorded << "act" }
    end

    it "rescues an error raised by an act_before, skipping the act" do
      klazz.act_before -> { raise ArgumentError, "before" }

      expect(dispatch(klazz, :create).first).to eq 204
      expect(events).to eq ["rescued before"]
    end

    it "rescues an error raised by an act_after" do
      klazz.act_after -> { raise ArgumentError, "after" }

      expect(dispatch(klazz, :create).first).to eq 204
      expect(events).to eq ["act", "rescued after"]
    end
  end
end
