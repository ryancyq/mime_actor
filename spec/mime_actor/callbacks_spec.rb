# frozen_string_literal: true

require "action_view/testing/resolvers"

require "mime_actor"

RSpec.describe MimeActor::Callbacks do
  describe "declaring" do
    include_context "with a mime_actor controller"

    it "rejects an invalid action filter" do
      expect { klazz.act_before :callback, action: "create" }.to raise_error(ArgumentError)
    end

    it "rejects an unsupported format filter" do
      expect { klazz.act_after :callback, format: :unknown }.to raise_error(ArgumentError)
    end

    [{}, { except: :show }, { if: :show, unless: :create }, { unless: nil }, { if: [] },
     { unless: ["show"] }].each do |filter|
      it "rejects action: #{filter.inspect}" do
        expect { klazz.act_before :callback, action: filter }.to raise_error(ArgumentError)
      end
    end

    it "validates excluded formats at registration" do
      expect { klazz.act_around :callback, format: { unless: %i[html unknown] } }.to raise_error(ArgumentError)
    end
  end

  describe "act callbacks sequence" do
    include_context "with a mime_actor controller"

    let(:sequence) { [] }

    before do
      before_callbacks
      around_callbacks
      after_callbacks
      klazz.act_on_action :create, :show, format: %i[xml html json], with: -> { head :ok }
    end

    def declare(kind, name, action: nil, format: nil)
      recorded = sequence
      klazz.public_send(:"act_#{kind}", name, action: action, format: format)
      klazz.define_method(name) do |&block|
        recorded << name
        block&.call
      end
    end

    context "with or without action filter" do
      let(:before_callbacks) do
        declare :before, :my_act_before_one
        declare :before, :my_act_before_two, action: :create
        declare :before, :my_act_before_three
      end
      let(:around_callbacks) do
        declare :around, :my_act_around_one
        declare :around, :my_act_around_two, action: :create
        declare :around, :my_act_around_three
      end
      let(:after_callbacks) do
        declare :after, :my_act_after_one
        declare :after, :my_act_after_two, action: :create
        declare :after, :my_act_after_three
      end

      it "calls in order" do
        dispatch(klazz_instance, :create, :html)
        expect(sequence).to eq %i[
          my_act_before_one
          my_act_before_two
          my_act_before_three
          my_act_around_one
          my_act_around_two
          my_act_around_three
          my_act_after_three
          my_act_after_two
          my_act_after_one
        ]
      end
    end

    context "with conditional action and format filters" do
      let(:before_callbacks) do
        declare :before, :only_create, action: { if: :create }
        declare :before, :except_create, action: { unless: :create }
      end
      let(:around_callbacks) do
        declare :around, :wrap, action: %i[create show], format: { if: %i[html json] }
      end
      let(:after_callbacks) do
        declare :after, :finish, action: { unless: %i[show edit] }, format: { unless: :json }
      end

      it "runs matching callbacks in order" do
        dispatch(klazz_instance, :create, :html)
        expect(sequence).to eq %i[only_create wrap finish]
      end

      it "excludes an action even if the format matches" do
        dispatch(klazz_instance, :show, :html)
        expect(sequence).to eq %i[except_create wrap]
      end

      it "excludes a format even if the action matches" do
        dispatch(klazz_instance, :create, :json)
        expect(sequence).to eq %i[only_create wrap]
      end

      it "skips the wrapper for other formats" do
        dispatch(klazz_instance, :create, :xml)
        expect(sequence).to eq %i[only_create finish]
      end
    end

    context "with format filter" do
      let(:before_callbacks) do
        declare :before, :my_act_before_one
        declare :before, :my_act_before_two, action: :create
        declare :before, :my_act_before_three, action: :create, format: :html
        declare :before, :my_act_before_four
      end
      let(:around_callbacks) do
        declare :around, :my_act_around_one
        declare :around, :my_act_around_two, action: :create, format: :html
        declare :around, :my_act_around_three, action: :create
        declare :around, :my_act_around_four
      end
      let(:after_callbacks) do
        declare :after, :my_act_after_one, format: :html
        declare :after, :my_act_after_two
        declare :after, :my_act_after_three, action: :create
        declare :after, :my_act_after_four
      end

      it "calls in order" do
        dispatch(klazz_instance, :create, :html)
        expect(sequence).to eq %i[
          my_act_before_one
          my_act_before_two
          my_act_before_three
          my_act_before_four
          my_act_around_one
          my_act_around_two
          my_act_around_three
          my_act_around_four
          my_act_after_four
          my_act_after_three
          my_act_after_two
          my_act_after_one
        ]
      end
    end

    context "with different action/format filters" do
      let(:before_callbacks) do
        declare :before, :before_a, action: %i[create show]
        declare :before, :before_f, format: %i[json html]
        declare :before, :before_anything
      end
      let(:around_callbacks) do
        declare :around, :around_a, action: :show
        declare :around, :around_f, format: :json
        declare :around, :around_anything
      end
      let(:after_callbacks) do
        declare :after, :after_a, action: :create
        declare :after, :after_f, format: :html
        declare :after, :after_a_f, action: :show, format: :json
        declare :after, :after_anything
      end

      context "with action name :create" do
        it "calls xml callbacks in order" do
          dispatch(klazz_instance, :create, :xml)
          expect(sequence).to eq %i[
            before_a
            before_anything
            around_anything
            after_anything
            after_a
          ]
        end

        it "calls html callbacks in order" do
          dispatch(klazz_instance, :create, :html)
          expect(sequence).to eq %i[
            before_a
            before_f
            before_anything
            around_anything
            after_anything
            after_f
            after_a
          ]
        end

        it "calls json callbacks in order" do
          dispatch(klazz_instance, :create, :json)
          expect(sequence).to eq %i[
            before_a
            before_f
            before_anything
            around_f
            around_anything
            after_anything
            after_a
          ]
        end
      end

      context "with action name :show" do
        it "calls xml callbacks in order" do
          dispatch(klazz_instance, :show, :xml)
          expect(sequence).to eq %i[
            before_a
            before_anything
            around_a
            around_anything
            after_anything
          ]
        end

        it "calls html callbacks in order" do
          dispatch(klazz_instance, :show, :html)
          expect(sequence).to eq %i[
            before_a
            before_f
            before_anything
            around_a
            around_anything
            after_anything
            after_f
          ]
        end

        it "calls json callbacks in order" do
          dispatch(klazz_instance, :show, :json)
          expect(sequence).to eq %i[
            before_a
            before_f
            before_anything
            around_a
            around_f
            around_anything
            after_anything
            after_a_f
          ]
        end
      end
    end
  end

  describe "halting" do
    include_context "with a mime_actor controller"

    let(:events) { [] }

    before do
      recorded = events
      klazz.act_before -> { recorded << :first_before }
      klazz.act_before :respond_early
      klazz.act_before -> { recorded << :later_before }
      klazz.act_around :around_act
      klazz.define_method(:around_act) do |&block|
        recorded << :around
        block.call
      end
      klazz.act_after -> { recorded << :after }
      klazz.act_on_action :create, format: :html, with: -> { recorded << :act }
    end

    {
      "redirects" => [302, -> { redirect_to "/events" }],
      "renders"   => [200, -> { render plain: "early" }],
      "heads"     => [202, -> { head :accepted }]
    }.each do |description, (expected_status, respond)|
      [ActionController::Base, ActionController::API].each do |base|
        context "when an act_before #{description} on #{base}" do
          let(:controller_base) { base }

          before { klazz.define_method(:respond_early, &respond) }

          it "skips the later callbacks and the act" do
            expect(dispatch(klazz, :create).first).to eq expected_status
            expect(events).to eq [:first_before]
          end
        end
      end
    end

    context "when an act_before responds on #{ActionController::Metal}" do
      let(:controller_base) { ActionController::Metal }

      before { klazz.define_method(:respond_early) { self.response_body = "early" } }

      it "skips the later callbacks and the act" do
        expect(dispatch(klazz, :create).last.body).to eq "early"
        expect(events).to eq [:first_before]
      end
    end

    context "when an act_before throws :abort" do
      before { klazz.define_method(:respond_early) { throw :abort } }

      it "skips the later callbacks and the act" do
        expect(dispatch(klazz, :create).first).to eq 204
        expect(events).to eq [:first_before]
      end

      it "still renders the template of the action by default" do
        klazz.define_singleton_method(:controller_path) { "events" }
        klazz.view_paths = [ActionView::FixtureResolver.new("events/create.html.erb" => "event: <%= @event.inspect %>")]
        klazz.act_on_action :create, format: :html, with: -> { @event = "created" }

        expect(dispatch(klazz, :create).last.body).to eq "event: nil"
        expect(events).to eq [:first_before]
      end
    end

    context "when an act_around does not yield" do
      before do
        recorded = events
        klazz.define_method(:respond_early) { nil }
        klazz.act_around ->(_, _block) { recorded << :blocking_around }
      end

      it "skips the act, like ActiveSupport::Callbacks the act_after still runs" do
        expect(dispatch(klazz, :create).first).to eq 204
        expect(events).to eq %i[first_before later_before around blocking_around after]
      end
    end

    context "when no act_before responds" do
      before { klazz.define_method(:respond_early) { nil } }

      it "runs the act and the act_after" do
        expect(dispatch(klazz, :create).first).to eq 204
        expect(events).to eq %i[first_before later_before around act after]
      end
    end
  end

  describe "prepended and appended callbacks" do
    include_context "with a mime_actor controller"

    let(:events) { [] }

    before do
      recorded = events
      klazz.act_before -> { recorded << :before }
      klazz.append_act_before -> { recorded << :appended_before }
      klazz.prepend_act_before -> { recorded << :prepended_before }
      klazz.act_around :around_act
      klazz.prepend_act_around :prepended_around_act
      klazz.act_after -> { recorded << :after }
      klazz.prepend_act_after -> { recorded << :prepended_after }
      klazz.append_act_after -> { recorded << :appended_after }
      %i[around_act prepended_around_act].each do |name|
        klazz.define_method(name) do |&block|
          recorded << :"#{name}_in"
          block.call
          recorded << :"#{name}_out"
        end
      end
      klazz.act_on_action :create, format: :html, with: -> { recorded << :act }
    end

    it "places the prepended callbacks first in the chain, the appended ones last" do
      dispatch(klazz, :create)

      expect(events).to eq %i[
        prepended_around_act_in prepended_before before appended_before around_act_in act
        appended_after after around_act_out prepended_around_act_out prepended_after
      ]
    end
  end
end
