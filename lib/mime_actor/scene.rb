# frozen_string_literal: true

# :markup: markdown

require "mime_actor/validator"

require "abstract_controller"
require "active_support/concern"
require "active_support/core_ext/class/attribute"

module MimeActor
  # @api private
  class ActionMethods < Module; end

  # # MimeActor Scene
  #
  # Scene provides configuration for `action` + `format` definitions
  #
  # @example register a `html` format on action `create`
  #   act_on_action :create, format: :html
  #
  # @example register `html`, `json` formats on actions `index`, `show`
  #   act_on_action :index, :show, format: [:html, :json]
  #
  # @example register a `html` format on action `index` with respond handler method
  #   act_on_action :index, format: :html, with: :render_html
  #
  # @example register a `html` format on action `index` with respond handler Proc
  #   act_on_action :index, format: :html, with: -> { render html: "<h1>my header</h1>" }
  #
  # @example register a `html` format on action `index` with respond handler block
  #   act_on_action :index, format: :html do
  #     render :index
  #   end
  #
  # NOTE: Calling the same `action`/`format` multiple times will overwrite previous `action` + `format` definitions.
  #
  # Included through `MimeActor::Action`, which brings in the controller modules it relies on.
  #
  module Scene
    extend ActiveSupport::Concern

    included do
      class_attribute :acting_scenes, instance_accessor: false, instance_predicate: false, default: {}.freeze
    end

    module ClassMethods
      # Register `action` + `format` definitions.
      #
      # @param action a collection of `action`
      # @param format a single `format` or a collection of `format`
      # @param with the respond handler for the given `action` + `format`
      # @param block the `block` to be yielded for the given `action` + `format`
      #
      # @example register a `html` format on action `create`
      #   act_on_action :create, format: :html
      #
      # @example register `html`, `json` formats on actions `index`, `show`
      #   act_on_action :index, :show, format: [:html, :json]
      #
      # @example register a `html` format on action `index` with respond handler method
      #   act_on_action :index, format: :html, with: :render_html
      #
      #   # the given method should be defined in the class
      #   def render_html; end
      #
      # @example register a `html` format on action `index` with respond handler Proc
      #   act_on_action :index, format: :html, with: -> { render html: "<h1>my header</h1>" }
      #
      # @example register a `html` format on action `index` with respond handler block
      #   act_on_action :index, format: :html do
      #     render :index
      #   end
      #
      # Each `action` gets a base method, a method defined in the class or its ancestors takes precedence.
      # Without a method or a `with:` handler, the `action` renders its template, like an implicit action in Rails.
      #
      # NOTE: Once a subclass declares its own, it no longer sees the later declarations of its parent class,
      # like `rescue_from`.
      def act_on_action(*actions, format:, with: nil, &block)
        actions = actions.flatten
        raise ArgumentError, "format is required" if format.nil?
        raise ArgumentError, "provide either with: or a block" if !with.nil? && block_given?

        Validator.validate!(:actions, actions)
        Validator.validate!(:format_or_formats, format)
        Validator.validate!(:callable, with) unless with.nil?
        with = block if block_given?

        register_acting_scenes(actions, format, with)
        define_action_methods(actions)
      end

      private

      # copy-on-write, registrations must not leak into the parent class or sibling classes
      def register_acting_scenes(actions, format, with)
        scenes = acting_scenes.dup
        actions.each do |action|
          action_formats = scenes.fetch(action, {}).dup
          Array(format).each do |action_format|
            action_formats[action_format] = with
          end
          scenes[action] = action_formats.freeze
        end
        self.acting_scenes = scenes.freeze
      end

      # included rather than prepended, a method defined in the class wins
      def mime_actor_action_methods
        @mime_actor_action_methods ||= ActionMethods.new.tap { |mod| include mod }
      end

      def define_action_methods(actions)
        actions.each do |action|
          next if mime_actor_action_methods.method_defined?(action)

          mime_actor_action_methods.define_method(action) do
            if defined?(super) && action_method_defined?(action)
              super()
            elsif !action_template_exists?(action)
              raise action_not_found(action)
            end
          end
        end
        # module methods skip `method_added`, which resets the cache in controllers
        clear_action_methods! if respond_to?(:clear_action_methods!)
      end
    end

    private

    # Raises when a handler of the `action` is missing, before the act callbacks can run or rescue it.
    def verify_scene!(action)
      self.class.acting_scenes.fetch(action).each do |format, actor|
        case actor
        when Symbol
          next if respond_to?(actor, true)

          raise MimeActor::ActorNotFound.new(actor, "#{self.class.name}##{action} as #{format.to_s.upcase}")
        when nil
          raise action_not_found(action) unless action_method_defined?(action) || action_template_exists?(action)
        end
      end
    end

    # whether a method is defined, other than the base `action` method and the methods of every controller
    def action_method_defined?(action)
      method = self.class.instance_method(action)
      method = method.super_method while method && method.owner.is_a?(ActionMethods)
      !method.nil? && !AbstractController::Base.ancestors.include?(method.owner)
    end

    def action_template_exists?(action)
      respond_to?(:template_exists?, true) && template_exists?(action.to_s, _prefixes)
    end

    def action_not_found(action)
      message = "The action '#{action}' has no method, template or format handler for #{self.class.name}"
      AbstractController::ActionNotFound.new(message, self, action.to_s)
    end
  end
end
