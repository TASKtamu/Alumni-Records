require "csv"
require "uri"

# Temporary source/mapping/decisions live only in an encrypted POST form token.
# Preview never writes. Confirmation rechecks the database under a write lock.
class AlumniCsvImport
  MAX_BYTES = 1.megabyte
  MAX_ROWS = 500
  MAX_COLUMNS = 50
  MAX_CELL_BYTES = 16.kilobytes
  MAX_JSON_BYTES = 2.megabytes
  MAX_TOKEN_BYTES = 3.megabytes
  TOKEN_LIFETIME = 20.minutes
  TOKEN_PURPOSE = "alumni-csv-import-v1"
  BUILT_INS = %w[ name email linkedin_url company role years_involved ].freeze
  PARTS = %w[ first_name last_name year_joined year_end ].freeze
  DUPLICATE_CHOICES = { "Leave unchanged" => "skip", "Fill empty fields" => "append",
                        "Use CSV values" => "overwrite" }.freeze
  ALIASES = {
    "name" => "name", "full name" => "name", "first name" => "first_name", "last name" => "last_name",
    "email" => "email", "email address" => "email", "linkedin" => "linkedin_url",
    "linkedin url" => "linkedin_url", "company" => "company", "role" => "role",
    "years involved" => "years_involved", "year joined" => "year_joined", "year end" => "year_end"
  }.freeze

  class Error < StandardError
    attr_reader :errors

    def initialize(errors)
      @errors = Array(errors)
      super(@errors.join(" "))
    end
  end
  class StalePreview < Error; end

  Entry = Struct.new(:number, :attributes, :custom_values, :record, :action, keyword_init: true) do
    def missing_email? = attributes["email"].blank?
  end
  Review = Struct.new(:entries, :errors, :snapshot, :counts, keyword_init: true)
  Result = Struct.new(:created, :updated, :skipped, :unchanged, :missing_email, :missing_email_created, keyword_init: true) do
    def message
      prefix = created + updated == 0 ? "No records changed." : "Import completed."
      "#{prefix} Added: #{created}; updated: #{updated}; left alone: #{skipped}; already up to date: #{unchanged}. " \
        "Rows without email: #{missing_email} (added: #{missing_email_created})."
    end
  end

  def self.parse(upload)
    raise Error, "Choose a UTF-8 CSV file to upload." unless upload.respond_to?(:read)

    text = upload.read(MAX_BYTES + 1).to_s.dup.force_encoding(Encoding::UTF_8)
    raise Error, "CSV must be at most 1 MiB." if text.bytesize > MAX_BYTES
    raise Error, "CSV must contain valid UTF-8 text without null bytes." unless text.valid_encoding? && !text.include?("\0")

    csv = CSV.new(text.delete_prefix("\uFEFF"), field_size_limit: MAX_CELL_BYTES)
    headers = csv.shift&.map { |value| value.to_s.strip }
    raise Error, "CSV needs a header and at least one data row." if headers.blank?
    raise Error, "Use at most #{MAX_COLUMNS} columns." if headers.size > MAX_COLUMNS
    raise Error, "Column headers cannot be blank or longer than 100 characters." if headers.any? { |h| h.blank? || h.length > 100 }
    raise Error, "Column headers must be unique (ignoring case and surrounding spaces)." if headers.map(&:downcase).uniq.size != headers.size

    rows = []
    csv.each do |cells|
      number = csv.lineno # Spreadsheet record number, including the header and blank rows.
      raise Error, "Use at most 2,000 rows including blank rows." if number > 2_001
      next if cells.all?(&:blank?)
      raise Error, "Row #{number}: expected #{headers.size} columns, found #{cells.size}." if cells.size != headers.size
      raise Error, "Row #{number}: a cell exceeds 16 KiB." if cells.any? { |cell| cell.to_s.bytesize > MAX_CELL_BYTES }

      rows << { "number" => number, "cells" => cells.map { |cell| cell.to_s.strip } }
      raise Error, "Use at most #{MAX_ROWS} nonblank data rows." if rows.size > MAX_ROWS
    end
    raise Error, "CSV needs at least one nonblank data row." if rows.empty?

    source = { "headers" => headers, "rows" => rows }
    bounded_json!(source)
    source
  rescue CSV::MalformedCSVError => error
    raise Error, "Malformed CSV near row #{error.line_number}. Check quotes, commas, and UTF-8 encoding."
  end

  def self.encryptor
    key = Rails.application.key_generator.generate_key(TOKEN_PURPOSE, 32)
    ActiveSupport::MessageEncryptor.new(key, cipher: "aes-256-gcm", serializer: JSON)
  end

  def self.seal(state, user_id:, nonce:)
    payload = state.merge("user_id" => user_id, "nonce" => nonce)
    bounded_json!(payload)
    token = encryptor.encrypt_and_sign(payload, purpose: TOKEN_PURPOSE, expires_at: Time.at(state.fetch("expires_at")))
    raise Error, "Import state is too large. Split the CSV into smaller files." if token.bytesize > MAX_TOKEN_BYTES
    token
  end

  def self.open(token, user_id:, nonce:)
    unless token.is_a?(String) && token.bytesize <= MAX_TOKEN_BYTES && nonce.present?
      raise Error, "Import session is invalid or expired. Upload the CSV again."
    end
    state = encryptor.decrypt_and_verify(token, purpose: TOKEN_PURPOSE)
    unless state.is_a?(Hash) && state["user_id"] == user_id && state["nonce"] == nonce && state["expires_at"].to_i > Time.current.to_i
      raise Error, "Import session is invalid or expired. Upload the CSV again."
    end
    bounded_json!(state)
    state
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    raise Error, "Import session is invalid or expired. Upload the CSV again."
  end

  def self.bounded_json!(value)
    raise Error, "Import state is too large. Split the CSV into smaller files." if value.to_json.bytesize > MAX_JSON_BYTES
  end

  attr_reader :source, :mapping, :fields, :proposed_fields, :decisions

  def initialize(source, mapping: nil, decisions: {})
    @source = source
    @fields = FieldDefinition.ordered.to_a
    @mapping = mapping || default_mapping
    @decisions = decisions
  end

  def default_mapping
    source.fetch("headers").each_with_index.to_h do |header, index|
      destination = ALIASES[header.downcase]
      field = fields.find { |f| f.label.casecmp?(header) || f.key == header }
      destination ||= field ? "custom:#{field.key}" : "new"
      [ index.to_s, { "destination" => destination, "label" => header } ]
    end
  end

  def destinations
    BUILT_INS.map { |key| [ key.humanize, key ] } +
      PARTS.map { |key| [ key.humanize, key ] } +
      fields.map { |field| [ "#{field.label} (#{field.executive_only? ? 'private' : 'member visible'})", "custom:#{field.key}" ] } +
      [ [ "Add as a new private field", "new" ], [ "Do not import this column", "ignore" ] ]
  end

  def ignored_headers
    source["headers"].each_with_index.filter_map { |header, i| header if mapping.dig(i.to_s, "destination") == "ignore" }
  end

  def review(expected_snapshot: nil)
    @fields = FieldDefinition.ordered.to_a
    field_snapshot = fingerprint(fields.map(&:attributes))
    check_snapshot!(expected_snapshot["fields"], field_snapshot) if expected_snapshot
    prepare_mapping!
    normalize_decisions!
    incoming = source["rows"].map { |row| mapped_row(row) }
    errors = identity_errors(incoming)
    emails = incoming.filter_map { |row| row[:attributes]["email"].presence }.uniq
    # Never query nil/blank emails, and fetch the whole batch in one query.
    matches = emails.empty? ? {} : Alumnus.where("LOWER(BTRIM(email, E' \\t\\n\\r\\f\\013')) IN (?)", emails).order(:id).to_a.group_by { |a| a.email.strip.downcase }
    snapshot = {
      "fields" => field_snapshot,
      "matches" => fingerprint(matches.transform_values { |records| records.map(&:attributes) }),
      "maximum_id" => decisions["without_email"] && incoming.any? { |row| row[:attributes]["email"].blank? } ? Alumnus.maximum(:id) : nil
    }
    # Compare before interpreting old choices: an email may now match a different record, or a previously matched record may have been removed.
    check_snapshot!(expected_snapshot, snapshot) if expected_snapshot
    entries = incoming.map do |row|
      found = matches.fetch(row[:attributes]["email"], [])
      if found.size > 1
        errors << "Row #{row[:number]}: email matches multiple saved alumni. Correct the ambiguous records before reviewing again."
      end
      entry = Entry.new(**row, record: found.one? ? found.first : nil)
      entry.action = action_for(entry)
      if entry.action != "skip"
        candidate = entry.record ? Alumnus.instantiate(entry.record.attributes.deep_dup) : Alumnus.new
        apply_values(candidate, entry)
        errors.concat(candidate.errors.full_messages.map { |message| "Row #{entry.number}: #{message}" }) unless candidate.valid?
      end
      entry
    end
    counts = entries.group_by(&:action).transform_values(&:size)
    counts["missing_email"] = entries.count(&:missing_email?)
    Review.new(entries: entries, errors: errors, snapshot: snapshot, counts: counts)
  end

  def confirm!(snapshot)
    raise StalePreview, "Review the CSV before confirming." unless snapshot.is_a?(Hash)

    # The source is already parsed and bounded. Serialize writers, including ordinary Rails saves, because the schema has no normalized-email index.
    Alumnus.transaction do
      Alumnus.connection.execute("SET LOCAL lock_timeout = '5s'")
      Alumnus.connection.execute("LOCK TABLE alumni, field_definitions IN SHARE ROW EXCLUSIVE MODE")
      Alumnus.uncached do
        fresh = review(expected_snapshot: snapshot)
        raise Error, fresh.errors if fresh.errors.any?

        save_review!(fresh)
      end
    end
  rescue ActiveRecord::RecordInvalid => error
    raise Error, "#{@saving_context}: #{error.record.errors.full_messages.join(', ')}"
  rescue ActiveRecord::StatementInvalid, ActiveRecord::RecordNotSaved
    raise Error, "#{@saving_context || 'Database'}: could not save this batch. Refresh the review and retry; check field values if it fails again."
  end

  private

  def check_snapshot!(expected, current)
    raise StalePreview, "Saved alumni or field definitions changed. Refresh the review before confirming." unless expected == current
  end

  def prepare_mapping!
    @proposed_fields = []
    expected = source["headers"].each_index.map(&:to_s)
    raise Error, "Choose a destination for every source column." unless mapping.is_a?(Hash) && mapping.keys.sort == expected.sort

    allowed = destinations.map(&:last)
    targets = []
    mapping.each do |index, choice|
      destination = choice["destination"]
      raise Error, "Column #{source['headers'][index.to_i]}: choose a listed destination." unless allowed.include?(destination)
      next if destination == "ignore"

      if destination == "new"
        field = FieldDefinition.new(label: choice["label"], field_type: "text", visibility: "executive_only")
        raise Error, "Column #{source['headers'][index.to_i]}: #{field.errors.full_messages.join(', ')}" unless field.valid?
        # Also exclude virtual/special attributes, even though they are not SQL columns.
        if (PARTS + %w[ tag_ids new_tag_names tags notes visibility ]).include?(field.key)
          raise Error, "Column #{source['headers'][index.to_i]}: choose a label that is not a reserved attribute."
        end
        proposed_fields << field
        destination = "custom:#{field.key}"
      end
      targets << destination
    end
    raise Error, "Multiple columns map to the same destination. Choose different destinations or Ignore." if targets.uniq.size != targets.size
    if (targets.include?("name") && (targets & %w[ first_name last_name ]).any?) ||
        (targets.include?("years_involved") && (targets & %w[ year_joined year_end ]).any?)
      raise Error, "Map a combined name/years column or its separate parts, not both."
    end
    raise Error, "Map at least one column to import." if targets.empty?
  end

  def normalize_decisions!
    bulk = decisions.fetch("duplicates", "skip")
    rows = decisions.fetch("rows", {})
    valid_rows = source["rows"].map { |row| row["number"].to_s }
    unless DUPLICATE_CHOICES.value?(bulk) && rows.is_a?(Hash) && (rows.keys - valid_rows).empty?
      raise Error, "Invalid review choices. Refresh the review."
    end
    without_email = [ true, "1" ].include?(decisions["without_email"])
    @decisions = { "duplicates" => bulk, "without_email" => without_email, "rows" => rows }
  end

  def mapped_row(row)
    values = {}
    custom_values = {}
    mapping.each do |index, choice|
      destination = choice["destination"]
      value = row["cells"][index.to_i]
      case destination
      when "ignore" then next
      when "new" then custom_values[choice["label"].to_s.squish.parameterize(separator: "_")] = value
      when /\Acustom:/ then custom_values[destination.delete_prefix("custom:")] = value
      else values[destination] = value
      end
    end
    if (values.keys & %w[ first_name last_name ]).any?
      values["name"] = values.values_at("first_name", "last_name").compact_blank.join(" ")
    end
    if (values.keys & %w[ year_joined year_end ]).any?
      values["years_involved"] = values.values_at("year_joined", "year_end").compact_blank.uniq.join(" - ")
    end
    values = values.slice(*BUILT_INS)
    values["email"] = values["email"].to_s.strip.downcase
    { number: row["number"], attributes: values, custom_values: custom_values }
  end

  def identity_errors(rows)
    errors = []
    groups = rows.reject { |row| row[:attributes]["email"].blank? }.group_by { |row| row[:attributes]["email"] }
    groups.each do |email, repeated|
      numbers = repeated.map { |row| row[:number] }.join(", ")
      valid = email.bytesize <= 254 && URI::MailTo::EMAIL_REGEXP.match?(email) && email.split("@", 2).last.include?(".")
      errors << "Row(s) #{numbers}: invalid email. Correct it in the CSV and upload again." unless valid
      errors << "Rows #{numbers}: repeated email in the CSV. Correct and upload again." if repeated.many?
    end
    errors
  end

  def action_for(entry)
    return decisions["without_email"] ? "create" : "skip" if entry.missing_email?

    choice = decisions["rows"][entry.number.to_s].presence
    choice ||= entry.record ? decisions["duplicates"] : "create"
    allowed = entry.record ? DUPLICATE_CHOICES.values : %w[ create skip ]
    raise Error, "Row #{entry.number}: choose a valid review action." unless allowed.include?(choice)
    choice
  end

  def apply_values(record, entry)
    attributes = entry.attributes.reject { |key, value| value.blank? || (entry.action == "append" && record[key].present?) }
    custom = entry.custom_values.reject { |key, value| value.blank? || (entry.action == "append" && record.custom_value(key).present?) }
    record.assign_attributes(attributes.slice(*BUILT_INS))
    # Manual editing still clears blanks. Imports never submit them here.
    record.assign_custom_data(custom) if custom.any?
  end

  def save_review!(review)
    included = review.entries.reject { |entry| entry.action == "skip" }
    used_keys = included.flat_map do |entry|
      entry.custom_values.filter_map do |key, value|
        key if value.present? && (entry.action != "append" || entry.record.custom_value(key).blank?)
      end
    end
    proposed_fields.select { |field| used_keys.include?(field.key) }.each do |field|
      @saving_context = "Field #{field.label}"
      field.save!
    end
    result = Result.new(created: 0, updated: 0, skipped: review.entries.size - included.size,
                        unchanged: 0, missing_email: review.counts["missing_email"], missing_email_created: 0)
    included.each do |entry|
      @saving_context = "Row #{entry.number}"
      record = entry.record || Alumnus.new
      apply_values(record, entry)
      outcome = record.new_record? ? :created : (record.changed? ? :updated : :unchanged)
      record.save!
      result[outcome] += 1
      result.missing_email_created += 1 if entry.missing_email?
    end
    result
  end

  def fingerprint(value)
    Digest::SHA256.hexdigest(value.to_json)
  end
end
