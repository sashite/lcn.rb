# frozen_string_literal: true

require "sashite/cell"
require "sashite/qpi"

module Sashite
  module Lcn
    # Represents a set of location conditions in LCN format
    #
    # This class provides an immutable, functional interface for working with
    # location conditions. All instances are frozen after creation to ensure
    # thread safety and prevent accidental mutations.
    #
    # Conditions are stored internally with symbol keys for Ruby idiomatic access
    # while supporting flexible input formats (string or symbol keys).
    #
    # @example Creating conditions
    #   conditions = Sashite::Lcn::Conditions.new(
    #     e4: "empty",
    #     f5: "enemy",
    #     h1: "C:+R"
    #   )
    #
    # @example Accessing conditions
    #   conditions[:e4]          # => "empty"
    #   conditions.locations     # => [:e4, :f5, :h1]
    #   conditions.size          # => 3
    #
    # @example Analyzing conditions
    #   conditions.empty_locations    # => [:e4]
    #   conditions.enemy_locations    # => [:f5]
    #   conditions.piece_locations    # => [:h1]
    #   conditions.keywords?      # => true
    #   conditions.qpi_identifiers? # => true
    class Conditions
      include Enumerable

      # Reserved keywords from LCN specification
      EMPTY_KEYWORD = "empty"
      ENEMY_KEYWORD = "enemy"
      RESERVED_KEYWORDS = [EMPTY_KEYWORD, ENEMY_KEYWORD].freeze

      # Error messages
      ERROR_INVALID_LOCATION = "Invalid CELL coordinate: %s"
      ERROR_INVALID_STATE = "Invalid state value: %s"
      ERROR_NOT_HASH = "Conditions data must be a Hash"

      # Create a new Conditions instance
      #
      # @param conditions_hash [Hash] validated conditions with symbol keys
      # @note The hash is duplicated and frozen to ensure immutability
      #
      # @example Direct creation with keyword arguments
      #   conditions = Sashite::Lcn::Conditions.new(
      #     e4: "empty",
      #     f5: "enemy"
      #   )
      def initialize(**conditions_hash)
        # Deep duplicate to ensure complete isolation
        @conditions = conditions_hash.dup.freeze
        freeze
      end

      # Parse and create a Conditions instance from raw data
      #
      # Accepts both string and symbol keys, normalizing to symbols internally.
      # Validates all locations and state values before creating the instance.
      #
      # @param data [Hash] conditions data with string or symbol keys
      # @return [Conditions] new validated instance
      # @raise [ArgumentError] if data is invalid
      #
      # @example Parse with string keys
      #   conditions = Sashite::Lcn::Conditions.parse({
      #     "e4" => "empty",
      #     "f5" => "enemy"
      #   })
      #
      # @example Parse with symbol keys
      #   conditions = Sashite::Lcn::Conditions.parse({
      #     e4: "empty",
      #     f5: "enemy"
      #   })
      def self.parse(data)
        raise ArgumentError, ERROR_NOT_HASH unless data.is_a?(Hash)

        validated = {}

        data.each do |location, state_value|
          location_str = location.to_s

          raise ArgumentError, format(ERROR_INVALID_LOCATION, location_str) unless Cell.valid?(location_str)

          raise ArgumentError, format(ERROR_INVALID_STATE, state_value) unless valid_state_value?(state_value)

          validated[location_str.to_sym] = state_value
        end

        new(**validated)
      end

      # Convert to hash with symbol keys
      #
      # @return [Hash] conditions as a hash with symbol keys
      def to_h
        @conditions.dup
      end

      # Get state value for a location
      #
      # @param location [Symbol, String] the location coordinate
      # @return [String, nil] state value or nil if location not present
      #
      # @example
      #   conditions[:e4]     # => "empty"
      #   conditions["e4"]    # => "empty"
      #   conditions[:z9]     # => nil
      def [](location)
        @conditions[location.to_sym]
      end

      # Get array of all location symbols
      #
      # @return [Array<Symbol>] all location coordinates as symbols
      def locations
        @conditions.keys
      end

      # Get number of conditions
      #
      # @return [Integer] number of location conditions
      def size
        @conditions.size
      end

      # Check if no conditions are specified
      #
      # @return [Boolean] true if no conditions
      def empty?
        @conditions.empty?
      end

      # Check if location has a condition
      #
      # @param location [Symbol, String] the location to check
      # @return [Boolean] true if location has a condition
      def location?(location)
        @conditions.key?(location.to_sym)
      end

      # Check if location uses valid CELL coordinate
      #
      # @param location [Symbol, String] the location to validate
      # @return [Boolean] true if valid CELL coordinate
      def valid_location?(location)
        Cell.valid?(location.to_s)
      end

      # Check if state value is valid
      #
      # @param value [Object] the value to validate
      # @return [Boolean] true if valid state value
      def valid_state_value?(value)
        self.class.valid_state_value?(value)
      end

      # Get array of keyword state values used
      #
      # @return [Array<String>] unique keywords used in conditions
      #
      # @example
      #   conditions.keywords  # => ["empty", "enemy"]
      def keywords
        @conditions.values.select { |v| RESERVED_KEYWORDS.include?(v) }.uniq
      end

      # Get array of QPI identifiers used
      #
      # @return [Array<String>] unique QPI identifiers used in conditions
      #
      # @example
      #   conditions.qpi_identifiers  # => ["C:+R", "c:p"]
      def qpi_identifiers
        @conditions.values.reject { |v| RESERVED_KEYWORDS.include?(v) }.uniq
      end

      # Check if any keywords are used
      #
      # @return [Boolean] true if any reserved keywords are present
      def keywords?
        @conditions.values.any? { |v| RESERVED_KEYWORDS.include?(v) }
      end

      # Check if any QPI identifiers are used
      #
      # @return [Boolean] true if any QPI identifiers are present
      def qpi_identifiers?
        @conditions.values.any? { |v| !RESERVED_KEYWORDS.include?(v) }
      end

      # Get locations requiring empty state
      #
      # @return [Array<Symbol>] locations that must be empty
      #
      # @example
      #   conditions.empty_locations  # => [:e4, :f1, :g1]
      def empty_locations
        @conditions.select { |_, v| v == EMPTY_KEYWORD }.keys
      end

      # Get locations requiring enemy pieces
      #
      # @return [Array<Symbol>] locations that must contain enemy pieces
      #
      # @example
      #   conditions.enemy_locations  # => [:f5]
      def enemy_locations
        @conditions.select { |_, v| v == ENEMY_KEYWORD }.keys
      end

      # Get locations requiring specific pieces
      #
      # @return [Array<Symbol>] locations with QPI piece requirements
      #
      # @example
      #   conditions.piece_locations  # => [:h1, :e1]
      def piece_locations
        @conditions.reject { |_, v| RESERVED_KEYWORDS.include?(v) }.keys
      end

      # Iterate over location-state pairs
      #
      # @yield [location, state_value] each location-state pair
      # @yieldparam location [Symbol] location coordinate as symbol
      # @yieldparam state_value [String] state value
      # @return [Enumerator] if no block given
      #
      # @example
      #   conditions.each do |location, state|
      #     puts "#{location}: #{state}"
      #   end
      def each(&)
        return enum_for(:each) unless block_given?

        @conditions.each(&)
      end

      # Iterate over locations only
      #
      # @yield [location] each location
      # @yieldparam location [Symbol] location coordinate as symbol
      # @return [Enumerator] if no block given
      #
      # @example
      #   conditions.each_location do |location|
      #     puts location
      #   end
      def each_location(&)
        return enum_for(:each_location) unless block_given?

        @conditions.each_key(&)
      end

      # Iterate over state values only
      #
      # @yield [state_value] each state value
      # @yieldparam state_value [String] state value
      # @return [Enumerator] if no block given
      #
      # @example
      #   conditions.each_state_value do |state|
      #     puts state
      #   end
      def each_state_value(&)
        return enum_for(:each_state_value) unless block_given?

        @conditions.each_value(&)
      end

      # Check equality with another Conditions instance
      #
      # @param other [Object] object to compare with
      # @return [Boolean] true if conditions are equal
      def ==(other)
        return false unless other.is_a?(self.class)

        @conditions == other.to_h
      end

      # Alias for == to ensure proper equality in collections
      alias eql? ==

      # Generate hash code for use in Hash and Set
      #
      # @return [Integer] hash code
      def hash
        [self.class, @conditions].hash
      end

      # String representation for debugging
      #
      # @return [String] human-readable representation
      def inspect
        "#<#{self.class.name} #{@conditions.inspect}>"
      end

      # String representation
      #
      # @return [String] conditions as string
      def to_s
        @conditions.to_s
      end

      # Check if a state value is valid (class method for internal use)
      #
      # @param value [Object] the value to validate
      # @return [Boolean] true if valid state value
      def self.valid_state_value?(value)
        return false unless value.is_a?(String)

        # Check if it's a reserved keyword
        return true if RESERVED_KEYWORDS.include?(value)

        # Otherwise, check if it's a valid QPI identifier
        Qpi.valid?(value)
      end
    end
  end
end
