# frozen_string_literal: true

require "mime_actor"

RSpec.describe MimeActor::Scene do
  include_context "with a mime_actor controller"

  describe "#act_on_action" do
    it_behaves_like "composable scene action", "Nil", acceptance: false do
      let(:action_filter) { nil }
      let(:error_class_raised) { ArgumentError }
      let(:error_message_raised) { "invalid actions, got: nil" }
    end
    it_behaves_like "composable scene action", "Empty Array", acceptance: false do
      let(:action_filter) { [] }
      let(:error_class_raised) { ArgumentError }
      let(:error_message_raised) { "actions must not be empty" }
    end
    it_behaves_like "composable scene action", "Symbol" do
      let(:action_filter) { :create }
    end
    it_behaves_like "composable scene action", "Array of Symbol" do
      let(:action_filter) { %i[index create] }
    end
    it_behaves_like "composable scene action", "String", acceptance: false do
      let(:action_filter) { "create" }
      let(:error_class_raised) { ArgumentError }
      let(:error_message_raised) { "invalid actions, got: \"create\"" }
    end
    it_behaves_like "composable scene action", "Array of String", acceptance: false do
      let(:action_filter) { %w[index create] }
      let(:error_class_raised) { ArgumentError }
      let(:error_message_raised) { "invalid actions, got: \"index\", \"create\"" }
    end
    it_behaves_like "composable scene action", "Array of String/Symbol", acceptance: false do
      let(:action_filter) { [:index, "create"] }
      let(:error_class_raised) { ArgumentError }
      let(:error_message_raised) { "invalid actions, got: \"create\"" }
    end
    it_behaves_like "composable scene action", "#new" do
      let(:action_filter) { :new }
    end

    it_behaves_like "composable scene format", "Nil", acceptance: false do
      let(:format_filter) { nil }
      let(:error_class_raised) { ArgumentError }
      let(:error_message_raised) { "format is required" }
    end
    it_behaves_like "composable scene format", "Empty Array", acceptance: false do
      let(:format_filter) { [] }
      let(:error_class_raised) { ArgumentError }
      let(:error_message_raised) { "formats must not be empty" }
    end

    describe "supported format" do
      it_behaves_like "composable scene format", "Symbol" do
        let(:format_filter) { :xml }
      end
      it_behaves_like "composable scene format", "Array of Symbol" do
        let(:format_filter) { %i[html xml] }
      end
    end

    describe "unsupported format" do
      it_behaves_like "composable scene format", "Array of Nil", acceptance: false do
        let(:format_filter) { [nil] }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { "invalid formats, got: nil" }
      end
      it_behaves_like "composable scene format", "extension synonym", acceptance: false do
        let(:format_filter) { :xhtml }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { "invalid format, got: :xhtml" }
      end
      it_behaves_like "composable scene format", "Symbol", acceptance: false do
        let(:format_filter) { :my_custom }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { "invalid format, got: :my_custom" }
      end
      it_behaves_like "composable scene format", "Array of Symbol", acceptance: false do
        let(:format_filter) { %i[html my_custom xml] }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { "invalid formats, got: :my_custom" }
      end
    end

    describe "action method" do
      it_behaves_like "composable scene action method", "single format, single action" do
        let(:action_filter) { :index }
        let(:format_filter) { :json }
      end
      it_behaves_like "composable scene action method", "multiple formats, single action" do
        let(:action_filter) { :show }
        let(:format_filter) { %i[html json xml] }
      end
      it_behaves_like "composable scene action method", "single format, multiple actions" do
        let(:action_filter) { %i[index create] }
        let(:format_filter) { :xml }
      end
      it_behaves_like "composable scene action method", "multiple formats, multiple actions" do
        let(:format_filter) { %i[json pdf] }
        let(:action_filter) { %i[create update] }
      end
    end

    describe "#with" do
      describe "when block is not given" do
        let(:compose) { klazz.act_on_action :create, format: :html }

        it "optional" do
          expect { compose }.not_to raise_error
        end
      end

      describe "when block is given" do
        let(:empty_block) { proc {} }
        let(:compose) { klazz.act_on_action :create, format: :html, with: proc {}, &empty_block }

        it "must be absent" do
          expect { compose }.to raise_error(ArgumentError, "provide either with: or a block")
        end
      end

      it_behaves_like "composable scene with handler", "Proc", Proc do
        let(:handler) { proc {} }
      end
      it_behaves_like "composable scene with handler", "Lambda", Proc do
        let(:handler) { -> {} }
      end
      it_behaves_like "composable scene with handler", "Symbol", Symbol do
        let(:handler) { :custom_handler }
      end
      it_behaves_like "composable scene with handler", "String", String, acceptance: false do
        let(:handler) { "custom_handler" }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { "\"custom_handler\" must be a Symbol or Proc" }
      end
      it_behaves_like "composable scene with handler", "Method", Method, acceptance: false do
        let(:handler) { method(:to_s) }
        let(:error_class_raised) { ArgumentError }
        let(:error_message_raised) { %r{Method.*[.#]to_s.* must be a Symbol or Proc} }
      end
    end

    describe "#block" do
      let(:empty_block) { proc {} }
      let(:compose) { klazz.act_on_action :show, format: :html, &empty_block }

      it "be the handler" do
        expect(klazz.acting_scenes).to be_empty
        expect { compose }.not_to raise_error
        expect(klazz.acting_scenes).not_to be_empty
        expect(klazz.acting_scenes).to include(show: { html: kind_of(Proc) })
      end
    end

    describe "when is called multiple times" do
      it "merges the scenes" do
        expect(klazz.acting_scenes).to be_empty
        klazz.act_on_action(:index, :create, format: :html)
        expect(klazz.acting_scenes).to include(
          index:  { html: anything },
          create: { html: anything }
        )
        klazz.act_on_action(:create, :update, format: :xml)
        expect(klazz.acting_scenes).to include(
          index:  { html: anything },
          create: { html: anything, xml: anything },
          update: { xml: anything }
        )
        klazz.act_on_action(:create, :show, format: %i[json xml])
        expect(klazz.acting_scenes).to include(
          index:  { html: anything },
          create: { html: anything, xml: anything, json: anything },
          update: { xml: anything },
          show:   { json: anything, xml: anything }
        )
      end
    end
  end

  it "accepts an array of actions" do
    klazz.act_on_action %i[index show], format: :html

    expect(klazz.acting_scenes).to eq(index: { html: nil }, show: { html: nil })
  end

  describe "format registered after inclusion" do
    before do
      klazz # include before the MIME type exists
      Mime::Type.register "application/x-mime-actor-late", :mime_actor_late
    end

    after { Mime::Type.unregister :mime_actor_late }

    it "accepts the format" do
      expect { klazz.act_on_action :create, format: :mime_actor_late }.not_to raise_error
      expect { klazz.act_on_action :index, format: %i[html mime_actor_late] }.not_to raise_error
      expect(klazz.acting_scenes).to include(create: { mime_actor_late: nil })
    end
  end
end
