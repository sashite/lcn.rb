# frozen_string_literal: true

require "simplecov"

SimpleCov.command_name "Unit Tests"
SimpleCov.start

# Tests for Sashite::Lcn (Location Condition Notation)
#
# Tests the LCN implementation for Ruby, covering validation,
# parsing, condition analysis, and data access
# according to the LCN Specification v1.0.0.
#
# @see https://sashite.dev/specs/lcn/1.0.0/ LCN Specification v1.0.0
#
# This test suite validates strict compliance with the official specification
# and includes all examples provided in the spec documentation.

require_relative "lib/sashite-lcn"
require "set"

# Helper function to run a test and report errors
def run_test(name)
  print "  #{name}... "
  yield
  puts "✓ Success"
rescue StandardError => e
  warn "✗ Failure: #{e.message}"
  warn "    #{e.backtrace.first}"
  exit(1)
end

puts
puts "Tests for Sashite::Lcn (Location Condition Notation) v1.0.0"
puts "Validating compliance with LCN Specification v1.0.0"
puts "Specification: https://sashite.dev/specs/lcn/1.0.0/"
puts

# ============================================================================
# MODULE-LEVEL VALIDATION TESTS
# ============================================================================

run_test("Module LCN validation accepts valid conditions") do
  valid_conditions = [
    {},  # Empty conditions
    { "e4" => "empty" },  # Single empty keyword
    { "f5" => "enemy" },  # Single enemy keyword
    { "h1" => "C:+R" },   # Single QPI identifier
    { "e4" => "empty", "f5" => "enemy" },  # Multiple keywords
    { "h1" => "C:+R", "e1" => "C:+K" },    # Multiple QPI identifiers
    { "f1" => "empty", "g1" => "empty", "h1" => "C:+R" },  # Mixed conditions

    # Extended examples
    { "b2" => "empty", "c3" => "empty", "d4" => "empty" },  # Path clearance
    { "e1" => "S:P", "e2" => "S:P", "e3" => "S:P", "e4" => "S:P",
      "e5" => "S:P", "e6" => "S:P", "e7" => "S:P", "e8" => "S:P", "e9" => "S:P" },  # File restriction
    { "f6" => "empty", "f5" => "c:-p" },  # En passant conditions

    # All valid QPI formats
    { "a1" => "C:K", "a2" => "c:k", "a3" => "S:+R", "a4" => "s:-r" },

    # Multi-dimensional CELL coordinates
    { "a1A" => "empty", "b2B" => "enemy", "c3C" => "X:K" },

    # Symbol keys should also be accepted
    { e4: "empty", f5: "enemy" },
    { h1: "C:+R", e1: "C:+K" }
  ]

  valid_conditions.each do |conditions|
    raise "#{conditions.inspect} should be valid" unless Sashite::Lcn.valid?(conditions)
  end
end

run_test("Module LCN validation rejects invalid conditions") do
  invalid_conditions = [
    # Not a Hash
    nil,
    "",
    "e4:empty",
    ["e4", "empty"],
    123,

    # Invalid CELL coordinates
    { "" => "empty" },
    { "1nvalid" => "empty" },
    { "a0" => "empty" },  # Zero in coordinate
    { "1a" => "empty" },  # Wrong order
    { "E4" => "empty" },  # Wrong case for CELL
    { "*" => "empty" },   # HAND notation not allowed in LCN

    # Invalid state values
    { "e4" => "" },
    { "e4" => nil },
    { "e4" => "unknown" },
    { "e4" => "occupied" },
    { "e4" => 123 },
    { "e4" => true },
    { "e4" => ["empty"] },

    # Invalid QPI identifiers
    { "e4" => "C" },       # Incomplete QPI
    { "e4" => ":K" },      # Missing SIN component
    { "e4" => "C:" },      # Missing PIN component
    { "e4" => "Chess:King" },  # Invalid format
    { "e4" => "C:k" },     # Semantic mismatch
    { "e4" => "c:K" },     # Semantic mismatch

    # Mixed valid and invalid
    { "e4" => "empty", "1nvalid" => "enemy" },
    { "e4" => "empty", "f5" => "unknown" }
  ]

  invalid_conditions.each do |conditions|
    raise "#{conditions.inspect} should be invalid" if Sashite::Lcn.valid?(conditions)
  end
end

# ============================================================================
# MODULE-LEVEL PARSING TESTS
# ============================================================================

run_test("Module parse creates Conditions instances") do
  data = { "e4" => "empty", "f5" => "enemy" }
  conditions = Sashite::Lcn.parse(data)

  raise "parse should return Conditions instance" unless conditions.is_a?(Sashite::Lcn::Conditions)
  raise "conditions should have correct size" unless conditions.size == 2
  raise "conditions should have correct values" unless conditions[:e4] == "empty" && conditions[:f5] == "enemy"
end

run_test("Module parse accepts string and symbol keys") do
  string_keys = { "e4" => "empty", "f5" => "enemy" }
  symbol_keys = { e4: "empty", f5: "enemy" }
  mixed_keys = { "e4" => "empty", f5: "enemy" }

  conditions1 = Sashite::Lcn.parse(string_keys)
  conditions2 = Sashite::Lcn.parse(symbol_keys)
  conditions3 = Sashite::Lcn.parse(mixed_keys)

  # All should produce the same result with symbol keys internally
  raise "string keys should work" unless conditions1[:e4] == "empty"
  raise "symbol keys should work" unless conditions2[:e4] == "empty"
  raise "mixed keys should work" unless conditions3[:e4] == "empty"

  # All should be equal
  raise "different key types should produce equal results" unless conditions1 == conditions2
  raise "mixed keys should produce equal results" unless conditions2 == conditions3
end

run_test("Module parse raises errors for invalid data") do
  # Not a Hash
  begin
    Sashite::Lcn.parse("not a hash")
    raise "Should have raised error for non-Hash"
  rescue ArgumentError => e
    raise "Error should mention Hash requirement" unless e.message.include?("Hash")
  end

  # Invalid CELL coordinate
  begin
    Sashite::Lcn.parse({ "1nvalid" => "empty" })
    raise "Should have raised error for invalid CELL"
  rescue ArgumentError => e
    raise "Error should mention invalid CELL coordinate" unless e.message.include?("Invalid CELL coordinate")
  end

  # Invalid state value
  begin
    Sashite::Lcn.parse({ "e4" => "unknown" })
    raise "Should have raised error for invalid state value"
  rescue ArgumentError => e
    raise "Error should mention invalid state value" unless e.message.include?("Invalid state value")
  end
end

# ============================================================================
# CONDITIONS CLASS TESTS
# ============================================================================

run_test("Conditions initialization with keyword arguments") do
  conditions = Sashite::Lcn::Conditions.new(
    e4: "empty",
    f5: "enemy",
    h1: "C:+R"
  )

  raise "conditions should be frozen" unless conditions.frozen?
  raise "conditions should have correct size" unless conditions.size == 3
  raise "conditions should have correct values" unless conditions[:e4] == "empty"
  raise "conditions should have correct values" unless conditions[:f5] == "enemy"
  raise "conditions should have correct values" unless conditions[:h1] == "C:+R"
end

run_test("Conditions.parse with validation") do
  # Valid data
  data = { "e4" => "empty", "f5" => "enemy", "h1" => "C:+R" }
  conditions = Sashite::Lcn::Conditions.parse(data)

  raise "parse should create valid conditions" unless conditions.size == 3
  raise "parse should convert keys to symbols" unless conditions.locations == [:e4, :f5, :h1]

  # Invalid CELL coordinate
  begin
    Sashite::Lcn::Conditions.parse({ "1nvalid" => "empty" })
    raise "Should have raised error"
  rescue ArgumentError => e
    raise "Error should mention CELL coordinate" unless e.message.include?("CELL coordinate")
  end

  # Invalid state value
  begin
    Sashite::Lcn::Conditions.parse({ "e4" => "unknown" })
    raise "Should have raised error"
  rescue ArgumentError => e
    raise "Error should mention state value" unless e.message.include?("state value")
  end
end

# ============================================================================
# DATA ACCESS TESTS
# ============================================================================

run_test("Conditions data access methods") do
  conditions = Sashite::Lcn::Conditions.new(
    e4: "empty",
    f5: "enemy",
    h1: "C:+R"
  )

  # Bracket access with symbols
  raise "should access with symbol" unless conditions[:e4] == "empty"
  raise "should access with symbol" unless conditions[:f5] == "enemy"
  raise "should access with symbol" unless conditions[:h1] == "C:+R"

  # Bracket access with strings
  raise "should access with string" unless conditions["e4"] == "empty"
  raise "should access with string" unless conditions["f5"] == "enemy"
  raise "should access with string" unless conditions["h1"] == "C:+R"

  # Non-existent location
  raise "should return nil for non-existent location" unless conditions[:z9].nil?

  # to_h method
  hash = conditions.to_h
  raise "to_h should return hash with symbol keys" unless hash == { e4: "empty", f5: "enemy", h1: "C:+R" }
  raise "to_h should return a copy" if hash.equal?(conditions.instance_variable_get(:@conditions))

  # locations method
  raise "locations should return array of symbols" unless conditions.locations == [:e4, :f5, :h1]

  # size method
  raise "size should be 3" unless conditions.size == 3

  # empty? method
  raise "should not be empty" if conditions.empty?

  empty_conditions = Sashite::Lcn::Conditions.new
  raise "empty conditions should be empty" unless empty_conditions.empty?
  raise "empty conditions should have size 0" unless empty_conditions.size == 0
end

run_test("Conditions query methods") do
  conditions = Sashite::Lcn::Conditions.new(
    e4: "empty",
    f5: "enemy",
    h1: "C:+R"
  )

  # location?
  raise "should have location e4" unless conditions.location?(:e4)
  raise "should have location e4 (string)" unless conditions.location?("e4")
  raise "should not have location z9" if conditions.location?(:z9)

  # valid_location?
  raise "e4 should be valid location" unless conditions.valid_location?("e4")
  raise "invalid should not be valid location" if conditions.valid_location?("1nvalid")
  raise "a0 should not be valid location" if conditions.valid_location?("a0")

  # valid_state_value?
  raise "empty should be valid state" unless conditions.valid_state_value?("empty")
  raise "enemy should be valid state" unless conditions.valid_state_value?("enemy")
  raise "C:K should be valid state" unless conditions.valid_state_value?("C:K")
  raise "unknown should not be valid state" if conditions.valid_state_value?("unknown")
end

# ============================================================================
# STATE ANALYSIS TESTS
# ============================================================================

run_test("Conditions keyword and QPI analysis") do
  conditions = Sashite::Lcn::Conditions.new(
    e4: "empty",
    f1: "empty",
    f5: "enemy",
    h1: "C:+R",
    e1: "C:+K",
    a7: "c:p"
  )

  # Keywords
  keywords = conditions.keywords
  raise "should have 2 keywords" unless keywords.size == 2
  raise "should include empty" unless keywords.include?("empty")
  raise "should include enemy" unless keywords.include?("enemy")

  # QPI identifiers
  qpis = conditions.qpi_identifiers
  raise "should have 3 QPI identifiers" unless qpis.size == 3
  raise "should include C:+R" unless qpis.include?("C:+R")
  raise "should include C:+K" unless qpis.include?("C:+K")
  raise "should include c:p" unless qpis.include?("c:p")

  # keywords?
  raise "should have keywords" unless conditions.keywords?

  # qpi_identifiers?
  raise "should have QPI identifiers" unless conditions.qpi_identifiers?

  # Test with only keywords
  keyword_only = Sashite::Lcn::Conditions.new(e4: "empty", f5: "enemy")
  raise "keyword-only should have keywords" unless keyword_only.keywords?
  raise "keyword-only should not have QPI identifiers" if keyword_only.qpi_identifiers?

  # Test with only QPI
  qpi_only = Sashite::Lcn::Conditions.new(h1: "C:+R", e1: "C:+K")
  raise "QPI-only should not have keywords" if qpi_only.keywords?
  raise "QPI-only should have QPI identifiers" unless qpi_only.qpi_identifiers?
end

run_test("Conditions categorized location access") do
  conditions = Sashite::Lcn::Conditions.new(
    e4: "empty",
    f1: "empty",
    g1: "empty",
    f5: "enemy",
    f6: "enemy",
    h1: "C:+R",
    e1: "C:+K",
    a7: "c:p"
  )

  # empty_locations
  empty_locs = conditions.empty_locations
  raise "should have 3 empty locations" unless empty_locs.size == 3
  raise "should include e4" unless empty_locs.include?(:e4)
  raise "should include f1" unless empty_locs.include?(:f1)
  raise "should include g1" unless empty_locs.include?(:g1)

  # enemy_locations
  enemy_locs = conditions.enemy_locations
  raise "should have 2 enemy locations" unless enemy_locs.size == 2
  raise "should include f5" unless enemy_locs.include?(:f5)
  raise "should include f6" unless enemy_locs.include?(:f6)

  # piece_locations
  piece_locs = conditions.piece_locations
  raise "should have 3 piece locations" unless piece_locs.size == 3
  raise "should include h1" unless piece_locs.include?(:h1)
  raise "should include e1" unless piece_locs.include?(:e1)
  raise "should include a7" unless piece_locs.include?(:a7)
end

# ============================================================================
# ITERATION TESTS
# ============================================================================

run_test("Conditions iteration methods") do
  conditions = Sashite::Lcn::Conditions.new(
    e4: "empty",
    f5: "enemy",
    h1: "C:+R"
  )

  # each method
  pairs = []
  conditions.each do |location, state|
    pairs << [location, state]
  end
  raise "each should yield 3 pairs" unless pairs.size == 3
  raise "each should yield symbols for locations" unless pairs.all? { |loc, _| loc.is_a?(Symbol) }
  raise "each should include e4:empty" unless pairs.include?([:e4, "empty"])
  raise "each should include f5:enemy" unless pairs.include?([:f5, "enemy"])
  raise "each should include h1:C:+R" unless pairs.include?([:h1, "C:+R"])

  # each returns Enumerator when no block given
  enum = conditions.each
  raise "each without block should return Enumerator" unless enum.is_a?(Enumerator)
  raise "Enumerator should have correct size" unless enum.to_a.size == 3

  # each_location method
  locations = []
  conditions.each_location { |loc| locations << loc }
  raise "each_location should yield 3 locations" unless locations.size == 3
  raise "each_location should yield symbols" unless locations.all? { |loc| loc.is_a?(Symbol) }
  raise "each_location should include all locations" unless locations.sort == [:e4, :f5, :h1].sort

  # each_state_value method
  states = []
  conditions.each_state_value { |state| states << state }
  raise "each_state_value should yield 3 states" unless states.size == 3
  raise "each_state_value should include all states" unless states.sort == ["empty", "enemy", "C:+R"].sort

  # Enumerable methods should work
  raise "map should work" unless conditions.map { |loc, state| "#{loc}:#{state}" }.sort == ["e4:empty", "f5:enemy", "h1:C:+R"].sort
  raise "select should work" unless conditions.select { |_, state| state == "empty" }.to_h == { e4: "empty" }
  raise "any? should work" unless conditions.any? { |_, state| state == "enemy" }
  raise "all? should work" if conditions.all? { |_, state| state == "empty" }
end

# ============================================================================
# IMMUTABILITY TESTS
# ============================================================================

run_test("Conditions immutability") do
  original_hash = { e4: "empty", f5: "enemy" }
  conditions = Sashite::Lcn::Conditions.new(**original_hash)

  # Instance should be frozen
  raise "conditions should be frozen" unless conditions.frozen?

  # Original hash modification should not affect conditions
  original_hash[:g6] = "C:K"
  raise "original hash modification should not affect conditions" unless conditions.size == 2
  raise "conditions should not have g6" if conditions.location?(:g6)

  # to_h should return a copy
  hash_copy = conditions.to_h
  hash_copy[:h7] = "S:P"
  raise "to_h modification should not affect conditions" unless conditions.size == 2
  raise "conditions should not have h7" if conditions.location?(:h7)

  # Locations array should be a copy
  locs = conditions.locations
  original_size = locs.size
  locs << :z9
  raise "locations modification should not affect conditions" unless conditions.locations.size == original_size
end

# ============================================================================
# EQUALITY AND HASH TESTS
# ============================================================================

run_test("Conditions equality and hash") do
  conditions1 = Sashite::Lcn::Conditions.new(e4: "empty", f5: "enemy")
  conditions2 = Sashite::Lcn::Conditions.new(e4: "empty", f5: "enemy")
  conditions3 = Sashite::Lcn::Conditions.new(f5: "enemy", e4: "empty")  # Different order
  conditions4 = Sashite::Lcn::Conditions.new(e4: "empty", f5: "enemy", h1: "C:+R")
  conditions5 = Sashite::Lcn::Conditions.new(e4: "empty", f5: "C:K")

  # Equality
  raise "identical conditions should be equal" unless conditions1 == conditions2
  raise "different order should be equal" unless conditions1 == conditions3
  raise "different size should not be equal" if conditions1 == conditions4
  raise "different values should not be equal" if conditions1 == conditions5

  # eql? should work the same as ==
  raise "eql? should work like ==" unless conditions1.eql?(conditions2)

  # Hash consistency
  raise "equal conditions should have same hash" unless conditions1.hash == conditions2.hash
  raise "equal conditions should have same hash (different order)" unless conditions1.hash == conditions3.hash

  # Should work in Set
  set = Set.new([conditions1, conditions2, conditions3])
  raise "set should deduplicate equal conditions" unless set.size == 1

  set.add(conditions4)
  set.add(conditions5)
  raise "set should contain 3 unique conditions" unless set.size == 3

  # Should work as Hash key
  hash = { conditions1 => "first", conditions2 => "second" }
  raise "equal conditions should map to same hash value" unless hash[conditions3] == "second"
end

# ============================================================================
# SPECIFICATION COMPLIANCE TESTS
# ============================================================================

run_test("Specification example: basic keywords") do
  # From spec: Basic Keywords section
  conditions = Sashite::Lcn.parse({
    "b2" => "empty",
    "c3" => "empty"
  })

  raise "should parse basic keywords" unless conditions[:b2] == "empty"
  raise "should parse basic keywords" unless conditions[:c3] == "empty"

  # Enemy keyword
  conditions = Sashite::Lcn.parse({
    "e5" => "enemy"
  })

  raise "should parse enemy keyword" unless conditions[:e5] == "enemy"
end

run_test("Specification example: QPI identifiers") do
  # From spec: QPI Identifiers section
  conditions = Sashite::Lcn.parse({
    "h1" => "C:+R",
    "e1" => "C:+K"
  })

  raise "should parse QPI identifiers" unless conditions[:h1] == "C:+R"
  raise "should parse QPI identifiers" unless conditions[:e1] == "C:+K"

  # Mixed constraints
  conditions = Sashite::Lcn.parse({
    "f1" => "empty",
    "g1" => "empty",
    "h1" => "C:+R"
  })

  raise "should parse mixed constraints" unless conditions[:f1] == "empty"
  raise "should parse mixed constraints" unless conditions[:g1] == "empty"
  raise "should parse mixed constraints" unless conditions[:h1] == "C:+R"
end

run_test("Specification example: common patterns") do
  # Path clearance
  path_conditions = Sashite::Lcn.parse({
    "b2" => "empty",
    "c3" => "empty",
    "d4" => "empty"
  })

  raise "should have 3 empty locations for path" unless path_conditions.empty_locations.size == 3

  # Capture conditions
  capture_conditions = Sashite::Lcn.parse({
    "f5" => "enemy"
  })

  raise "should have enemy at f5" unless capture_conditions[:f5] == "enemy"

  # Special move validation (castling)
  castling = Sashite::Lcn.parse({
    "f1" => "empty",
    "g1" => "empty",
    "h1" => "C:+R"
  })

  raise "should have correct castling setup" unless castling.empty_locations.size == 2
  raise "should have rook at h1" unless castling[:h1] == "C:+R"

  # En passant
  en_passant = Sashite::Lcn.parse({
    "f6" => "empty",
    "f5" => "c:-p"
  })

  raise "should have empty f6" unless en_passant[:f6] == "empty"
  raise "should have vulnerable pawn at f5" unless en_passant[:f5] == "c:-p"
end

run_test("Specification example: file restrictions") do
  # From spec: Shogi pawn drop restriction
  file_restriction = Sashite::Lcn.parse({
    "e1" => "S:P",
    "e2" => "S:P",
    "e3" => "S:P",
    "e4" => "S:P",
    "e5" => "S:P",
    "e6" => "S:P",
    "e7" => "S:P",
    "e8" => "S:P",
    "e9" => "S:P"
  })

  raise "should have 9 locations" unless file_restriction.size == 9
  raise "all should be S:P pieces" unless file_restriction.qpi_identifiers == ["S:P"]
  raise "should have no keywords" if file_restriction.keywords?
end

run_test("Specification example: empty object") do
  # From spec: Empty object means no conditions
  empty = Sashite::Lcn.parse({})

  raise "empty should be empty" unless empty.empty?
  raise "empty should have size 0" unless empty.size == 0
  raise "empty should have no locations" unless empty.locations.empty?
  raise "empty should have no keywords" if empty.keywords?
  raise "empty should have no QPI identifiers" if empty.qpi_identifiers?
end

# ============================================================================
# MULTI-DIMENSIONAL CELL COORDINATES TESTS
# ============================================================================

run_test("Multi-dimensional CELL coordinates") do
  # 3D coordinates
  conditions_3d = Sashite::Lcn.parse({
    "a1A" => "empty",
    "b2B" => "enemy",
    "c3C" => "C:K",
    "d4D" => "S:+P"
  })

  raise "should parse 3D coordinates" unless conditions_3d.size == 4
  raise "should have correct values for 3D" unless conditions_3d[:a1A] == "empty"
  raise "should have correct values for 3D" unless conditions_3d[:b2B] == "enemy"
  raise "should have correct values for 3D" unless conditions_3d[:c3C] == "C:K"
  raise "should have correct values for 3D" unless conditions_3d[:d4D] == "S:+P"

  # Extended alphabet
  conditions_extended = Sashite::Lcn.parse({
    "aa1AA" => "empty",
    "zz701ZZ" => "enemy"
  })

  raise "should parse extended alphabet" unless conditions_extended[:aa1AA] == "empty"
  raise "should parse extended alphabet" unless conditions_extended[:zz701ZZ] == "enemy"
end

# ============================================================================
# ERROR HANDLING TESTS
# ============================================================================

run_test("Comprehensive error messages") do
  # Invalid CELL coordinate
  begin
    Sashite::Lcn.parse({ "invalid_coord" => "empty" })
    raise "Should have raised error"
  rescue ArgumentError => e
    raise "Error should identify the invalid coordinate" unless e.message.include?("invalid_coord")
  end

  # Invalid state value
  begin
    Sashite::Lcn.parse({ "e4" => "occupied" })
    raise "Should have raised error"
  rescue ArgumentError => e
    raise "Error should identify the invalid state" unless e.message.include?("occupied")
  end

  # Invalid QPI format
  begin
    Sashite::Lcn.parse({ "e4" => "C:k" })  # Semantic mismatch
    raise "Should have raised error"
  rescue ArgumentError => e
    raise "Error should identify the invalid QPI" unless e.message.include?("C:k")
  end

  # Not a hash
  begin
    Sashite::Lcn::Conditions.parse([])
    raise "Should have raised error"
  rescue ArgumentError => e
    raise "Error should mention Hash requirement" unless e.message.include?("Hash")
  end
end

# ============================================================================
# CONTEXT DEPENDENCY TESTS
# ============================================================================

run_test("Enemy keyword context dependency") do
  # The enemy keyword should be accepted as valid even though its interpretation
  # depends on external context (reference piece)

  conditions = Sashite::Lcn.parse({
    "e4" => "enemy",
    "f5" => "enemy",
    "g6" => "enemy"
  })

  raise "should accept enemy keyword" unless conditions.enemy_locations.size == 3
  raise "enemy should be stored as-is" unless conditions[:e4] == "enemy"

  # LCN doesn't interpret enemy - that's up to the consuming specification
  # It just validates that it's a valid keyword
  raise "enemy should be a valid keyword" unless conditions.keywords.include?("enemy")
end

# ============================================================================
# PRACTICAL USAGE SCENARIOS
# ============================================================================

run_test("Practical usage: chess castling validation") do
  # Kingside castling requirements
  kingside_castling = Sashite::Lcn.parse({
    "f1" => "empty",
    "g1" => "empty",
    "h1" => "C:+R"  # Rook with castling rights
  })

  raise "should have 2 empty squares" unless kingside_castling.empty_locations.size == 2
  raise "should have rook at h1" unless kingside_castling[:h1] == "C:+R"

  # Queenside castling requirements
  queenside_castling = Sashite::Lcn.parse({
    "b1" => "empty",
    "c1" => "empty",
    "d1" => "empty",
    "a1" => "C:+R"
  })

  raise "should have 3 empty squares" unless queenside_castling.empty_locations.size == 3
  raise "should have rook at a1" unless queenside_castling[:a1] == "C:+R"
end

run_test("Practical usage: shogi drop restrictions") do
  # Cannot drop pawn on file with existing unpromoted pawn
  pawn_drop_restriction = Sashite::Lcn.parse({
    "e1" => "S:P", "e2" => "S:P", "e3" => "S:P",
    "e5" => "S:P", "e6" => "S:P", "e7" => "S:P",
    "e8" => "S:P", "e9" => "S:P"
  })

  # Note: e4 is missing - that's where we want to drop
  raise "should check 8 squares" unless pawn_drop_restriction.size == 8
  raise "all should be unpromoted pawns" unless pawn_drop_restriction.qpi_identifiers.all? { |qpi| qpi == "S:P" }
end

run_test("Practical usage: xiangqi cannon capture") do
  # Cannon needs exactly one piece to jump over for capture
  cannon_capture = Sashite::Lcn.parse({
    "b3" => "empty",
    "b4" => "empty",
    "b5" => "empty",
    "b6" => "empty",
    # b7 must NOT be empty (checked via deny in GGN)
    "b8" => "enemy"
  })

  # In GGN, this would be in 'must' field, and { "b7" => "empty" } would be in 'deny'
  raise "should have correct path setup" unless cannon_capture.empty_locations.size == 4
  raise "should have enemy at target" unless cannon_capture[:b8] == "enemy"
end

# ============================================================================
# PERFORMANCE TESTS
# ============================================================================

run_test("Performance: handle large condition sets") do
  # Create a large condition set
  large_data = {}
  ("a".."h").each do |file|
    (1..8).each do |rank|
      coord = "#{file}#{rank}"
      large_data[coord] = rank.even? ? "empty" : "enemy"
    end
  end

  conditions = Sashite::Lcn.parse(large_data)

  raise "should handle 64 conditions" unless conditions.size == 64
  raise "should have 32 empty locations" unless conditions.empty_locations.size == 32
  raise "should have 32 enemy locations" unless conditions.enemy_locations.size == 32

  # Access should be fast even with many conditions
  1000.times do
    value = conditions[:e4]
    raise "access should work" if value.nil?
  end
end

# ============================================================================
# DISPLAY METHODS TESTS
# ============================================================================

run_test("Conditions display methods") do
  conditions = Sashite::Lcn::Conditions.new(e4: "empty", f5: "enemy")

  # inspect method
  inspect_str = conditions.inspect
  raise "inspect should include class name" unless inspect_str.include?("Sashite::Lcn::Conditions")
  raise "inspect should include data" unless inspect_str.include?("e4")
  raise "inspect should include data" unless inspect_str.include?("empty")

  # to_s method
  string = conditions.to_s
  raise "to_s should include data" unless string.include?("e4")
  raise "to_s should include data" unless string.include?("empty")
end

# ============================================================================
# BOUNDARY AND EDGE CASES
# ============================================================================

run_test("Boundary cases") do
  # Empty conditions
  empty = Sashite::Lcn::Conditions.new
  raise "empty should be empty" unless empty.empty?
  raise "empty should have no keywords" unless empty.keywords.empty?
  raise "empty should have no QPI identifiers" unless empty.qpi_identifiers.empty?
  raise "empty iteration should work" unless empty.map { |k, v| [k, v] }.empty?

  # Single condition
  single = Sashite::Lcn::Conditions.new(e4: "empty")
  raise "single should have size 1" unless single.size == 1
  raise "single should not be empty" if single.empty?

  # All keywords
  all_keywords = Sashite::Lcn::Conditions.new(e4: "empty", f5: "enemy")
  raise "should have only keywords" unless all_keywords.keywords?
  raise "should not have QPI identifiers" if all_keywords.qpi_identifiers?

  # All QPI
  all_qpi = Sashite::Lcn::Conditions.new(e4: "C:K", f5: "S:+P")
  raise "should not have keywords" if all_qpi.keywords?
  raise "should have only QPI identifiers" unless all_qpi.qpi_identifiers?

  # Duplicate values (different locations, same state)
  duplicates = Sashite::Lcn::Conditions.new(e4: "empty", f5: "empty", g6: "empty")
  raise "keywords should be unique" unless duplicates.keywords == ["empty"]
end

run_test("Case sensitivity preservation") do
  # QPI identifiers are case-sensitive
  conditions = Sashite::Lcn.parse({
    "a1" => "C:K",   # First player
    "a2" => "c:k",   # Second player
    "a3" => "S:+R",  # First player enhanced
    "a4" => "s:+r"   # Second player enhanced
  })

  raise "should preserve QPI case" unless conditions[:a1] == "C:K"
  raise "should preserve QPI case" unless conditions[:a2] == "c:k"
  raise "should preserve QPI case" unless conditions[:a3] == "S:+R"
  raise "should preserve QPI case" unless conditions[:a4] == "s:+r"

  # All should be QPI identifiers
  raise "all should be QPI" unless conditions.qpi_identifiers.size == 4
  raise "none should be keywords" if conditions.keywords?
end

# ============================================================================
# FUNCTIONAL PROGRAMMING TESTS
# ============================================================================

run_test("Functional programming principles") do
  original_hash = { e4: "empty", f5: "enemy" }

  # Multiple creations from same hash should be independent
  conditions1 = Sashite::Lcn::Conditions.new(**original_hash)
  conditions2 = Sashite::Lcn::Conditions.new(**original_hash)

  raise "should create independent instances" if conditions1.equal?(conditions2)
  raise "should be equal in value" unless conditions1 == conditions2

  # Operations should not have side effects
  conditions1.to_h
  conditions1.locations
  conditions1.keywords
  conditions1.empty_locations

  raise "operations should not modify instance" unless conditions1 == conditions2

  # Pure functions - same input, same output
  10.times do
    test_conditions = Sashite::Lcn.parse({ "e4" => "empty" })
    raise "parse should be deterministic" unless test_conditions[:e4] == "empty"
  end
end

puts
puts "All LCN tests passed!"
puts
