# frozen_string_literal: true

require "mime_actor"

RSpec.describe MimeActor::Rescue do
  include_context "with a mime_actor controller"

  describe "#rescue_act_from" do
    describe "error filter" do
      let(:stub_namespace) { stub_const "OtherModule", Module.new }

      it "required" do
        expect { klazz.rescue_act_from }.to raise_error(ArgumentError, "error filter is required")
      end

      it_behaves_like "rescuable error filter", "Nil", acceptance: false do
        let(:error_filter) { nil }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { "nil must be a Class/Module or a String referencing a Class/Module" }
      end
      it_behaves_like "rescuable error filter", "Empty Array", acceptance: false do
        let(:error_filter) { [] }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { "error filter is required" }
      end
      it_behaves_like "rescuable error filter", "Class" do
        let(:error_filter) { stub_const "MyClass", Class.new }
      end
      it_behaves_like "rescuable error filter", "Module" do
        let(:error_filter) { stub_const "MyModule", Module.new }
      end
      it_behaves_like "rescuable error filter", "Class with namespace" do
        let(:error_filter) { stub_const "#{stub_namespace}::AnotherClass", Class.new }
      end
      it_behaves_like "rescuable error filter", "Module with namespace" do
        let(:error_filter) { stub_const "#{stub_namespace}::AnotherModule", Module.new }
      end
      it_behaves_like "rescuable error filter", "Multiple errors" do
        let(:error_filter) do
          [
            stub_const("MyClass", Class.new),
            stub_const("MyModule", Module.new),
            stub_const("OtherModule", Module.new),
            stub_const("#{stub_namespace}::AnotherClass", Class.new),
            stub_const("#{stub_namespace}::AnotherModule", Module.new)
          ]
        end
      end
      it_behaves_like "rescuable error filter", "String" do
        let(:error_filter) { "Object" }
      end
      it_behaves_like "rescuable error filter", "Integer", acceptance: false do
        let(:error_filter) { 100 }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { "100 must be a Class/Module or a String referencing a Class/Module" }
      end
    end

    describe "#format" do
      it_behaves_like "rescuable format filter", "Nil" do
        let(:format_filter) { nil }
      end
      it_behaves_like "rescuable format filter", "Empty Array", acceptance: false do
        let(:format_filter) { [] }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { "formats must not be empty" }
      end

      describe "supported format" do
        it_behaves_like "rescuable format filter", "Symbol" do
          let(:format_filter) { :json }
        end
        it_behaves_like "rescuable format filter", "Array of Symbol" do
          let(:format_filter) { %i[json html] }
        end
        it_behaves_like "rescuable format filter", "String", acceptance: false do
          let(:format_filter) { "json" }
          let(:error_class_raised) { ArgumentError }
          let(:error_message_raised) { "format must be a Symbol" }
        end
        it_behaves_like "rescuable format filter", "Array of String", acceptance: false do
          let(:format_filter) { %w[json html] }
          let(:error_class_raised) { ArgumentError }
          let(:error_message_raised) { "invalid formats, got: \"json\", \"html\"" }
        end
        it_behaves_like "rescuable format filter", "Array of Symbol/String", acceptance: false do
          let(:format_filter) { [:json, "html"] }
          let(:error_class_raised) { ArgumentError }
          let(:error_message_raised) { "invalid formats, got: \"html\"" }
        end
      end

      describe "unsupported format" do
        it_behaves_like "rescuable format filter", "Symbol", acceptance: false do
          let(:format_filter) { :my_json }
          let(:error_class_raised) { ArgumentError }
          let(:error_message_raised) { "invalid format, got: :my_json" }
        end
        it_behaves_like "rescuable format filter", "Array of Symbol", acceptance: false do
          let(:format_filter) { %i[json my_json html my_html] }
          let(:error_class_raised) { ArgumentError }
          let(:error_message_raised) { "invalid formats, got: :my_json, :my_html" }
        end
        it_behaves_like "rescuable format filter", "String", acceptance: false do
          let(:format_filter) { "my_json" }
          let(:error_class_raised) { ArgumentError }
          let(:error_message_raised) { "format must be a Symbol" }
        end
        it_behaves_like "rescuable format filter", "Array of String", acceptance: false do
          let(:format_filter) { %w[json my_json html my_html] }
          let(:error_class_raised) { ArgumentError }
          let(:error_message_raised) { "invalid formats, got: \"json\", \"my_json\", \"html\", \"my_html\"" }
        end
        it_behaves_like "rescuable format filter", "Array of Symbol/String", acceptance: false do
          let(:format_filter) { [:json, :my_json, "html", "my_html"] }
          let(:error_class_raised) { ArgumentError }
          let(:error_message_raised) { "invalid formats, got: :my_json, \"html\", \"my_html\"" }
        end
      end
    end

    describe "#action" do
      it_behaves_like "rescuable action filter", "Nil" do
        let(:action_filter) { nil }
      end
      it_behaves_like "rescuable action filter", "Empty Array", acceptance: false do
        let(:action_filter) { [] }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { "actions must not be empty" }
      end
      it_behaves_like "rescuable action filter", "Symbol" do
        let(:action_filter) { :index }
      end
      it_behaves_like "rescuable action filter", "Array of Symbol" do
        let(:action_filter) { %i[debug load] }
      end
      it_behaves_like "rescuable action filter", "String", acceptance: false do
        let(:action_filter) { "index" }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { "action must be a Symbol" }
      end
      it_behaves_like "rescuable action filter", "Array of String", acceptance: false do
        let(:action_filter) { %w[debug load] }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { "invalid actions, got: \"debug\", \"load\"" }
      end
    end

    describe "#with" do
      describe "when block is not given" do
        let(:rescue_act) { klazz.rescue_act_from StandardError }

        it "required" do
          expect { rescue_act }.to raise_error(ArgumentError, "provide either with: or a block")
        end
      end

      describe "when block is given" do
        let(:empty_block) { proc {} }
        let(:rescue_act) do
          klazz.rescue_act_from StandardError, with: proc {}, &empty_block
        end

        it "must be absent" do
          expect { rescue_act }.to raise_error(ArgumentError, "provide either with: or a block")
        end
      end

      it_behaves_like "rescuable with handler", "Proc", Proc do
        let(:handler) { proc {} }
      end
      it_behaves_like "rescuable with handler", "Lambda", Proc do
        let(:handler) { -> {} }
      end
      it_behaves_like "rescuable with handler", "Symbol", Symbol do
        let(:handler) { :custom_handler }
      end
      it_behaves_like "rescuable with handler", "String", String, acceptance: false do
        let(:handler) { "custom_handler" }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { "\"custom_handler\" must be a Symbol or Proc" }
      end
      it_behaves_like "rescuable with handler", "Method", Method, acceptance: false do
        let(:handler) { method(:to_s) }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { %r{Method.*[.#]to_s.* must be a Symbol or Proc} }
      end
    end

    describe "#block" do
      let(:empty_block) { proc {} }
      let(:rescue_act) do
        klazz.rescue_act_from StandardError, &empty_block
      end

      it "be the handler" do
        expect(klazz.actor_rescuers).to be_empty
        expect { rescue_act }.not_to raise_error
        expect(klazz.actor_rescuers).not_to be_empty
        expect(klazz.actor_rescuers).to include(["StandardError", nil, nil, kind_of(Proc)])
      end
    end
  end

  describe "#rescue_act" do
    let(:error_class) { RuntimeError }

    it_behaves_like "rescuable actor handler", "emtpy actor_rescuers", acceptance: false

    it_behaves_like "rescuable actor handler", "non-matching actor_rescuers", acceptance: false do
      before do
        klazz.rescue_act_from ArgumentError, with: proc {}
        klazz.rescue_act_from NameError, with: proc {}
      end
    end

    it_behaves_like "rescuable actor handler", "defined class name" do
      before { klazz.rescue_act_from "RuntimeError", with: proc {} }
    end

    it_behaves_like "rescuable actor handler", "defined class name with namespace" do
      let(:error_class) { MimeActor::Error }

      before { klazz.rescue_act_from "MimeActor::Error", with: proc {} }
    end

    it_behaves_like "rescuable actor handler", "undefined class name", acceptance: false do
      before { klazz.rescue_act_from "MyError", with: proc {} }
    end

    it_behaves_like "rescuable actor handler", "error subclass" do
      let(:error_class) { stub_const "MyError", Class.new(RuntimeError) }

      before { klazz.rescue_act_from RuntimeError, with: proc {} }
    end

    it_behaves_like "rescuable actor handler", "method actor_rescuer" do
      before do
        klazz.define_method(:method_actor_rescuer) { |ex| equal?(ex) }
        klazz.rescue_act_from RuntimeError, with: :method_actor_rescuer
      end

      it "rescues with handler context" do
        allow(klazz_instance).to receive(:equal?)
        expect { rescuable }.not_to raise_error
        expect(klazz_instance).to have_received(:equal?).with(error_instance).once
      end
    end

    it_behaves_like "rescuable actor handler", "proc actor_rescuer" do
      before do
        klazz.rescue_act_from RuntimeError, with: proc { |ex| equal?(ex) }
      end

      it "rescues with handler context" do
        allow(klazz_instance).to receive(:equal?)
        expect { rescuable }.not_to raise_error
        expect(klazz_instance).to have_received(:equal?).with(error_instance).once
      end
    end

    it_behaves_like "rescuable actor handler", "lambda actor_rescuer" do
      before do
        klazz.rescue_act_from RuntimeError, with: ->(ex) { equal?(ex) }
      end

      it "rescues with handler context" do
        allow(klazz_instance).to receive(:equal?)
        expect { rescuable }.not_to raise_error
        expect(klazz_instance).to have_received(:equal?).with(error_instance).once
      end
    end

    it_behaves_like "rescuable actor handler", "error matching actor_rescuer" do
      before do
        klazz.rescue_act_from RuntimeError, with: -> { equal?(1) }
        klazz.rescue_act_from ArgumentError, with: -> { equal?(2) }
      end

      it "rescues with handler context" do
        allow(klazz_instance).to receive(:equal?)
        expect { rescuable }.not_to raise_error
        expect(klazz_instance).to have_received(:equal?).with(1).once
      end
    end

    it_behaves_like "rescuable actor handler", "action matching actor_rescuer" do
      let(:action_filter) { :create }

      before do
        klazz.rescue_act_from RuntimeError, action: :create, with: -> { equal?(1) }
        klazz.rescue_act_from RuntimeError, action: :index, with: -> { equal?(2) }
      end

      it "rescues with handler context" do
        allow(klazz_instance).to receive(:equal?)
        expect { rescuable }.not_to raise_error
        expect(klazz_instance).to have_received(:equal?).with(1).once
      end
    end

    it_behaves_like "rescuable actor handler", "format matching actor_rescuer" do
      let(:format_filter) { :json }

      before do
        klazz.rescue_act_from RuntimeError, format: :xml, with: -> { equal?(1) }
        klazz.rescue_act_from RuntimeError, format: :json, with: -> { equal?(2) }
        klazz.rescue_act_from RuntimeError, format: :html, with: -> { equal?(3) }
      end

      it "rescues with handler context" do
        allow(klazz_instance).to receive(:equal?)
        expect { rescuable }.not_to raise_error
        expect(klazz_instance).to have_received(:equal?).with(2).once
      end
    end

    it_behaves_like "rescuable actor handler", "error re-raised" do
      let(:error_re_raise) do
        begin
          raise "my original error"
        rescue StandardError
          raise ArgumentError, "my re-raised error"
        end
      rescue StandardError => e
        e
      end
      let(:error_instance) { error_re_raise }
      let(:error_instance_rescued) { error_re_raise.cause }

      before { klazz.rescue_act_from RuntimeError, with: proc {} }
    end

    it_behaves_like "rescuable actor handler", "action and format matching actor_rescuers" do
      let(:error_class) { stub_const "MyError", Class.new(StandardError) }
      let(:action_filter) { :create }
      let(:format_filter) { :json }

      before do
        klazz.rescue_act_from StandardError, with: proc { equal?(1) }
        klazz.rescue_act_from error_class, action: :create, format: :json, with: proc { equal?(2) }
        klazz.rescue_act_from error_class, format: :html, with: proc { equal?(3) }
        klazz.rescue_act_from StandardError, action: :index, format: :html, with: proc { equal?(4) }
      end

      it "rescues with handler context" do
        allow(klazz_instance).to receive(:equal?)
        expect { rescuable }.not_to raise_error
        expect(klazz_instance).to have_received(:equal?).with(2).once
      end

      it "rescues with fallback" do
        error = error_instance
        klazz.act_on_action :index, format: :json, with: -> { raise error }
        allow(klazz_instance).to receive(:equal?)
        expect { dispatch(klazz_instance, :index, :json) }.not_to raise_error
        expect(klazz_instance).to have_received(:equal?).with(1).once
      end
    end

    it_behaves_like "rescuable actor handler", "multiple matching actor_rescuers" do
      before do
        klazz.rescue_act_from RuntimeError, with: -> { equal?(1) }
        klazz.rescue_act_from RuntimeError, with: -> { equal?(2) }
        klazz.rescue_act_from RuntimeError, with: -> { equal?(3) }
      end

      it "rescues using most recently declared actor_rescuer" do
        allow(klazz_instance).to receive(:equal?)
        expect { rescuable }.not_to raise_error
        expect(klazz_instance).to have_received(:equal?).with(3).once
      end
    end

    context "when the act callbacks raise" do
      include_context "with a mime_actor controller"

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

    context "when rescuee is not string and symbol" do
      include_context "with rescuable actor handler"

      before do
        klazz.actor_rescuers = [[123, nil, nil, proc {}]]
      end

      it "raise #{TypeError}" do
        expect { rescuable }.to raise_error(TypeError, "class or module required")
      end
    end

    it "rescues an error of an anonymous class" do
      anonymous = Class.new(StandardError)
      klazz.act_on_action :create, format: :html, with: -> { raise anonymous }
      klazz.rescue_act_from anonymous, with: -> { render plain: "rescued" }

      expect(dispatch(klazz, :create).last.body).to eq "rescued"
    end

    context "when rescuee is a string naming a class-scoped constant" do
      include_context "with rescuable actor handler"

      let(:error_class) { klazz.const_get(:LocalError) }

      before do
        klazz.const_set(:LocalError, Class.new(StandardError))
        klazz.rescue_act_from "LocalError", with: -> { equal?(:local) }
      end

      it "resolves the constant from the class" do
        allow(klazz_instance).to receive(:equal?)
        expect(rescuable).to eq error_instance
        expect(klazz_instance).to have_received(:equal?).with(:local)
      end
    end
  end
end
