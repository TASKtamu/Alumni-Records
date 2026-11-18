require "rails_helper"

# Service-level coverage for the CSV import engine.

# These examples call AlumniCsvImport directly, without routes or rendered HTML.

# They cover these rules: parsing limits, column mapping, email identity, update choices, private fields, atomic confirmation, stale reviews, and encrypted temporary state.

RSpec.describe AlumniCsvImport do
  def importer(csv, **options)
    described_class.new(described_class.parse(StringIO.new(csv)), **options)
  end

  def confirm(import)
    import.confirm!(import.review.snapshot)
  end

  describe "CSV parsing" do
    it "reads realistic CSV formatting and preserves spreadsheet row numbers" do
      source = described_class.parse(StringIO.new(
        "\uFEFFCompany,Name,Email\r\n\r\n\"One, Inc.\r\nTwo\",Casey,ok@example.com\r\nOther,Person,invalid\r\n"
      ))
      expect(source["headers"]).to eq(%w[ Company Name Email ])
      expect(source["rows"].first).to eq(
        "number" => 3, "cells" => [ "One, Inc.\r\nTwo", "Casey", "ok@example.com" ]
      )

      review = described_class.new(source).review
      expect(review.errors.join).to include("Row(s) 4: invalid email")
    end

    it "rejects unreadable or structurally invalid CSV files" do
      invalid_files = {
        "empty" => "",
        "header only" => "Name\n",
        "blank rows only" => "Name\n\n \n",
        "blank header" => "Name,\nCasey,Smith\n",
        "duplicate headers" => "Name, name \nCasey,Smith\n",
        "wide row" => "Name\nCasey,Smith\n",
        "short row" => "Name,Company\nCasey\n",
        "malformed quotes" => "Name\n\"Casey\n",
        "invalid encoding" => "Name\n\xFF\n".b,
        "null byte" => "Name\nCasey\0\n"
      }

      invalid_files.each_value do |csv|
        expect { described_class.parse(StringIO.new(csv)) }.to raise_error(described_class::Error)
      end
    end

    it "enforces bounded uploads, rows, columns, headers, and cells" do
      expect { described_class.parse(nil) }.to raise_error(described_class::Error, /Choose/)

      oversized = StringIO.new("a" * (described_class::MAX_BYTES + 100))
      expect { described_class.parse(oversized) }.to raise_error(described_class::Error, /1 MiB/)
      expect(oversized.pos).to eq(described_class::MAX_BYTES + 1)

      expect(described_class.parse(StringIO.new("Name\n" + "Casey\n" * 500))["rows"].size).to eq(500)
      bounded_failures = [
        "Name\n" + "Casey\n" * 501,
        (1..51).map { |number| "Column #{number}" }.join(",") + "\nCasey\n",
        "N" * 101 + "\nCasey\n",
        "Name\n" + "a" * (described_class::MAX_CELL_BYTES + 1) + "\n",
        "Name\nCasey\n" + "\n" * 2_000
      ]
      bounded_failures.each do |csv|
        expect { described_class.parse(StringIO.new(csv)) }.to raise_error(described_class::Error)
      end
    end
  end

  describe "column mapping and new records" do
    let(:sample) do
      "First Name,Last Name,Year Joined,Year End,Linkedin,Phone Number\n" \
        "Casey,Practice,2022,,,001-555-0100\nSingle,,,2024,,\n"
    end

    it "leaves email-less rows out by default and never guesses a match" do
      existing = Alumnus.create!(name: "Casey Practice")
      import = importer(sample)
      review = import.review

      expect(review.errors).to be_empty
      expect(review.entries.map(&:record)).to eq([ nil, nil ])
      expect(review.entries.map(&:action)).to eq(%w[ skip skip ])
      expect { import.confirm!(review.snapshot) }.not_to change { [ Alumnus.count, FieldDefinition.count ] }
      expect(existing.reload.custom_data).to eq({})
    end

    it "explicitly creates name-only rows and reuses T5-26 private fields" do
      import = importer(sample, decisions: { "without_email" => "1" })
      expect { import.review }.not_to change { [ Alumnus.count, FieldDefinition.count ] }

      result = confirm(import)
      expect(result.to_h).to include(created: 2, missing_email: 2, missing_email_created: 2, skipped: 0)

      casey = Alumnus.find_by!(name: "Casey Practice")
      expect(casey.attributes).to include("email" => nil, "linkedin_url" => nil, "years_involved" => "2022")
      expect(casey.custom_value("phone_number")).to eq("001-555-0100")
      expect(Alumnus.find_by!(name: "Single").years_involved).to eq("2024")
      expect(FieldDefinition.find_by!(key: "phone_number").attributes).to include(
        "visibility" => "executive_only", "field_type" => "text"
      )
    end

    it "allows new alumni without a name" do
      excluded = importer("Company\nPractice Co\n")
      expect(excluded.review.errors).to be_empty

      included = importer("Company\nPractice Co\n", decisions: { "without_email" => "1" })
      expect(included.review.errors).to be_empty

      expect { confirm(included) }.to change(Alumnus, :count).by(1)
      expect(Alumnus.last.company).to eq("Practice Co")
      expect(Alumnus.last.name).to be_nil

      skipped_email = importer("Email\nnew@example.com\n", decisions: { "rows" => { "2" => "skip" } })
      expect(confirm(skipped_email).skipped).to eq(1)
      expect(Alumnus.count).to eq(1)
    end

    it "maps existing custom fields, ignores columns, and avoids unused field definitions" do
      phone = FieldDefinition.create!(label: "Phone Number", visibility: "executive_only")
      import = importer("Name,Other,Ignore Me\nCasey,00123,secret\n", decisions: { "without_email" => "1" })
      import.mapping["1"]["destination"] = "custom:#{phone.key}"
      import.mapping["2"]["destination"] = "ignore"

      expect(import.ignored_headers).to eq([ "Ignore Me" ])
      expect(confirm(import).created).to eq(1)
      expect(Alumnus.last.custom_data).to eq("phone_number" => "00123")
      expect(FieldDefinition.count).to eq(1)

      blank = importer("Name,Unused Extra\nOther,\n", decisions: { "without_email" => "1" })
      expect { confirm(blank) }.not_to change(FieldDefinition, :count)
    end

    it "rejects unsafe or ambiguous mappings using existing field rules" do
      collision_files = [
        "Name,Full Name\nA,B\n",
        "Name,First Name\nA,B\n",
        "Years Involved,Year End\n2022,2023\n",
        "Phone Number,Phone_Number\n1,2\n"
      ]
      collision_files.each do |csv|
        expect { importer(csv).review }.to raise_error(described_class::Error, /same destination|separate parts/)
      end

      unknown = importer("Name,Extra\nCasey,1\n")
      unknown.mapping["1"]["destination"] = "not_a_destination"
      expect { unknown.review }.to raise_error(described_class::Error, /listed destination/)

      FieldDefinition.create!(label: "Private Phone")
      [ "id", "tag_ids", "", "123", "x" * 51, "Private Phone" ].each do |label|
        import = importer("Name,Extra\nCasey,1\n")
        import.mapping["1"] = { "destination" => "new", "label" => label }
        expect { import.review }.to raise_error(described_class::Error)
      end
    end
  end

  describe "email identity and update choices" do
    let!(:record) do
      FieldDefinition.create!(label: "Phone", visibility: "executive_only")
      FieldDefinition.create!(label: "Major")
      Alumnus.create!(
        name: "Saved Name", email: " \tCASEY+team@Example.com\n ", company: "Saved Co",
        years_involved: "2021", custom_data: { "phone" => "001", "major" => "Business" },
        new_tag_names: [ "Finance" ]
      )
    end
    let(:csv) do
      "Name,Email,Company,Role,Years Involved,Phone\n" \
        "Incoming Name,casey+team@example.COM,Incoming Co,Analyst,,002\n"
    end

    it "normalizes trim and case while keeping dots and plus suffixes significant" do
      import = importer(csv)
      review = import.review
      expect(review.entries.first.record).to eq(record)
      expect(review.entries.first.action).to eq("skip")
      expect(confirm(import).skipped).to eq(1)
      expect(record.reload.name).to eq("Saved Name")

      distinct = importer("Name,Email\nNew,casey@example.com\nDot,ca.sey+team@example.com\n")
      expect(distinct.review.entries.map(&:record)).to eq([ nil, nil ])
      expect(confirm(distinct).created).to eq(2)

      victor = Alumnus.create!(name: "Victor", email: "\vVICTOR@example.com\v")
      expect(importer("Email,Role\nvictor@example.com,Analyst\n").review.entries.first.record).to eq(victor)
    end

    it "fills only empty fields and preserves existing custom data and associations" do
      result = confirm(importer(csv, decisions: { "duplicates" => "append" }))
      expect(result.updated).to eq(1)
      expect(record.reload.attributes).to include(
        "name" => "Saved Name", "company" => "Saved Co", "role" => "Analyst", "years_involved" => "2021"
      )
      expect(record.custom_data).to eq("phone" => "001", "major" => "Business")
      expect(record.tags.pluck(:name)).to eq([ "Finance" ])
    end

    it "uses nonblank CSV values without replacing unrelated or blank data" do
      result = confirm(importer(csv, decisions: { "duplicates" => "overwrite" }))
      expect(result.updated).to eq(1)
      expect(record.reload.attributes).to include(
        "name" => "Incoming Name", "company" => "Incoming Co", "role" => "Analyst", "years_involved" => "2021"
      )
      expect(record.custom_data).to eq("phone" => "002", "major" => "Business")
      expect(record.tags.pluck(:name)).to eq([ "Finance" ])

      blank = importer(
        "Email,Role,Phone\ncasey+team@example.com,Senior, \n",
        decisions: { "duplicates" => "overwrite" }
      )
      expect(confirm(blank).updated).to eq(1)
      expect(record.reload.name).to eq("Incoming Name")
      expect(record.custom_value("phone")).to eq("002")
    end

    it "honors per-row choices and reports unchanged records accurately" do
      other = Alumnus.create!(name: "Other", email: "other@example.com", company: "Same")
      import = importer(
        "Email,Company\ncasey+team@example.com,Changed\nother@example.com,Same\n",
        decisions: { "duplicates" => "overwrite", "rows" => { "2" => "skip" } }
      )
      result = confirm(import)

      expect(result.to_h).to include(created: 0, updated: 0, skipped: 1, unchanged: 1)
      expect(result.message).to include("No records changed.")
      expect(other.reload.company).to eq("Same")
    end

    it "rejects invalid, repeated, and ambiguous nonblank emails" do
      [ "not-an-email", "a@@example.com", "a@example" ].each do |email|
        review = importer("Name,Email\nCasey,#{email}\n").review
        expect(review.errors.join).to include("invalid email")
        expect(review.counts["missing_email"]).to eq(0)
      end

      repeated = importer("Name,Email\nCasey,SAME@example.com\nOther, same@example.com \n")
      expect(repeated.review.errors.join).to include("Rows 2, 3: repeated email")
      expect { confirm(repeated) }.to raise_error(described_class::Error, /repeated email/)

      Alumnus.create!(name: "Ambiguous", email: "casey+team@example.com")
      ambiguous = importer(csv)
      expect(ambiguous.review.errors.join).to include("Row 2: email matches multiple")
      expect { confirm(ambiguous) }.to raise_error(described_class::Error, /multiple saved/)
    end

    it "fetches all email matches once and never queries for blank emails" do
      queries = []
      subscriber = lambda do |_name, _start, _finish, _id, payload|
        queries << payload[:sql] if payload[:sql].include?("LOWER(BTRIM(email")
      end

      ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") do
        importer(csv + "No Email,,,,,\n").review
      end
      expect(queries.size).to eq(1)

      queries.clear
      ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") do
        importer("Name\nNo Email\n").review
      end
      expect(queries).to be_empty
    end
  end

  describe "atomic confirmation and stale reviews" do
    it "rolls back every alumnus and field definition after a late save failure" do
      import = importer("Name,Phone\nFirst,001\nFail,002\n", decisions: { "without_email" => "1" })
      snapshot = import.review.snapshot
      allow_any_instance_of(Alumnus).to receive(:save!).and_wrap_original do |method, *args|
        if method.receiver.name == "Fail"
          method.receiver.errors.add(:name, "failed late validation")
          raise ActiveRecord::RecordInvalid, method.receiver
        end
        method.call(*args)
      end

      expect { import.confirm!(snapshot) }.to raise_error(described_class::Error, /Row 3.*failed late validation/)
      expect(Alumnus.count).to eq(0)
      expect(FieldDefinition.count).to eq(0)
    end

    it "requires a fresh review when alumni matches, values, or fields change" do
      saved = Alumnus.create!(name: "Saved", email: "saved@example.com")
      changed = importer(
        "Email,Company\nsaved@example.com,Incoming\n",
        decisions: { "duplicates" => "overwrite" }
      )
      snapshot = changed.review.snapshot
      saved.update_columns(company: "Changed elsewhere")
      expect { changed.confirm!(snapshot) }.to raise_error(described_class::StalePreview)

      new_match = importer("Name,Email\nNew,new@example.com\n")
      snapshot = new_match.review.snapshot
      Alumnus.create!(name: "Elsewhere", email: "new@example.com")
      expect { new_match.confirm!(snapshot) }.to raise_error(described_class::StalePreview)

      field = FieldDefinition.create!(label: "Private Phone", visibility: "executive_only")
      changed_field = importer("Name,Email,Private Phone\nAnother,another@example.com,001\n")
      snapshot = changed_field.review.snapshot
      field.update!(visibility: "member")
      expect { changed_field.confirm!(snapshot) }.to raise_error(described_class::StalePreview)
    end

    it "prevents repeated email-less confirmation after any intervening creation" do
      import = importer("Name\nCasey\n", decisions: { "without_email" => "1" })
      snapshot = import.review.snapshot
      expect(import.confirm!(snapshot).created).to eq(1)
      expect { import.confirm!(snapshot) }.to raise_error(described_class::StalePreview)

      another = importer("Name\nOther\n", decisions: { "without_email" => "1" })
      snapshot = another.review.snapshot
      Alumnus.create!(name: "Unrelated")
      expect { another.confirm!(snapshot) }.to raise_error(described_class::StalePreview)
    end
  end

  describe "encrypted temporary state" do
    it "keeps source private, bounded, expiring, and bound to the user and session" do
      state = { "source" => { "name" => "Private Practice" }, "expires_at" => 20.minutes.from_now.to_i }
      token = described_class.seal(state, user_id: 7, nonce: "session-a")

      expect(token).not_to include("Private Practice")
      expect(described_class.open(token, user_id: 7, nonce: "session-a")["source"]).to eq(state["source"])
      expect(described_class.encryptor.decrypt_and_verify(token, purpose: "another-purpose")).to be_nil

      invalid_attempts = [
        -> { described_class.open(token, user_id: 8, nonce: "session-a") },
        -> { described_class.open(token, user_id: 7, nonce: "session-b") },
        -> { described_class.open(nil, user_id: 7, nonce: "session-a") },
        -> { described_class.open(token.reverse, user_id: 7, nonce: "session-a") },
        -> { described_class.open("a" * (described_class::MAX_TOKEN_BYTES + 1), user_id: 7, nonce: "session-a") },
        lambda {
          expired = described_class.seal(
            state.merge("expires_at" => 1.minute.ago.to_i), user_id: 7, nonce: "session-a"
          )
          described_class.open(expired, user_id: 7, nonce: "session-a")
        },
        lambda {
          described_class.seal(
            state.merge("large" => "a" * described_class::MAX_JSON_BYTES), user_id: 7, nonce: "session-a"
          )
        }
      ]
      invalid_attempts.each do |attempt|
        expect(&attempt).to raise_error(described_class::Error)
      end
    end
  end
end
