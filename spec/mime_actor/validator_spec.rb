# frozen_string_literal: true

require "mime_actor"

RSpec.describe MimeActor::Validator do
  describe ".validate!" do
    it "passes a valid value" do
      expect { described_class.validate!(:action, :index) }.not_to raise_error
    end

    it "raises the error of the rule" do
      expect { described_class.validate!(:action, "index") }.to raise_error(ArgumentError)
    end

    it "raises #{NameError} for an unknown rule" do
      expect { described_class.validate!(:unknown, :index) }.to raise_error(NameError, %r{unknown})
    end
  end

  {
    action:            {
      accepts: { "Symbol" => :index },
      rejects: { "String" => "index", "Nil" => nil }
    },
    actions:           {
      accepts: { "Array of Symbol" => %i[index show] },
      rejects: { "Empty Array" => [], "Array of String" => %w[index], "Array of Symbol/String" => [:index, "show"] }
    },
    action_or_actions: {
      accepts: { "Symbol" => :index, "Array of Symbol" => %i[index show] },
      rejects: { "String" => "index", "Empty Array" => [], "Array of Symbol/String" => [:index, "show"] }
    },
    format:            {
      accepts: { "Symbol" => :json },
      rejects: { "String" => "json", "extension synonym" => :xhtml, "unregistered Symbol" => :unknown }
    },
    formats:           {
      accepts: { "Array of Symbol" => %i[html json] },
      rejects: {
        "Empty Array"                  => [],
        "Array of Nil"                 => [nil],
        "Array of String"              => %w[html],
        "Array of unregistered Symbol" => %i[html unknown]
      }
    },
    format_or_formats: {
      accepts: { "Symbol" => :json, "Array of Symbol" => %i[html json] },
      rejects: { "String" => "json", "Empty Array" => [], "Array of unregistered Symbol" => %i[html unknown] }
    },
    klazz:             {
      accepts: { "Class" => StandardError, "Module" => Comparable, "String" => "StandardError" },
      rejects: { "Nil" => nil, "Integer" => 100 }
    },
    callable:          {
      accepts: { "Symbol" => :handler, "Proc" => proc {}, "Lambda" => -> {} },
      rejects: { "String" => "handler", "Method" => 1.method(:to_s), "Lambda with arguments" => ->(arg) { arg } }
    }
  }.each do |rule, cases|
    describe ".validate_#{rule}" do
      cases[:accepts].each do |name, value|
        it "accepts #{name}" do
          expect(described_class.public_send(:"validate_#{rule}", value)).to be_nil
        end
      end

      cases[:rejects].each do |name, value|
        it "rejects #{name}" do
          expect(described_class.public_send(:"validate_#{rule}", value)).to be_a(ArgumentError)
        end
      end
    end
  end

  it "names the rejected actions and formats only" do
    expect(described_class.validate_actions([:index, "show"]).message).to end_with "\"show\""
    expect(described_class.validate_formats(%i[html unknown]).message).to end_with ":unknown"
  end

  it "allows a lambda the arguments it is called with" do
    expect(described_class.validate_callable(->(error) { error }, 1)).to be_nil
    expect(described_class.validate_callable(->(error, format) { [error, format] }, 1)).to be_a(ArgumentError)
  end
end
