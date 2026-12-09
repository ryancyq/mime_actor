# frozen_string_literal: true

# :markup: markdown

require "set"

module MimeActor
  class Error < StandardError
    def inspect
      "<#{self.class.name}> #{message}"
    end

    def generate_message
      self.class.name
    end
  end

  class ActorError < Error
    attr_reader :actor, :scene

    # @param scene where the actor is called, e.g. `EventsController#show as JSON`
    def initialize(actor, scene = nil)
      @actor = actor
      @scene = scene
      super(generate_message)
    end
  end

  class ActorNotFound < ActorError
    def generate_message
      scene ? "#{actor.inspect} not found for #{scene}" : "#{actor.inspect} not found"
    end
  end
end
