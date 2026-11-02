require "rails_helper"
require "timeout"

# Concurrency coverage is isolated because it needs real independent PostgreSQL connections and cannot use the transaction that normally wraps each example.

# It proves the final database lock/recheck prevents two users from committing the same reviewed email-less batch twice.

RSpec.describe "Concurrent alumni CSV confirmations", type: :model do
  self.use_transactional_tests = false

  it "commits the same reviewed email-less batch only once" do
    name = "CSV concurrency #{SecureRandom.hex(8)}"
    source = AlumniCsvImport.parse(StringIO.new("Name\n#{name}\n"))
    ready = Queue.new
    proceed = Queue.new
    threads = 2.times.map do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          import = AlumniCsvImport.new(source, decisions: { "without_email" => "1" })
          snapshot = import.review.snapshot
          ready << true
          proceed.pop
          begin
            import.confirm!(snapshot)
          rescue AlumniCsvImport::Error => error
            error
          end
        end
      end
    end
    outcomes = Timeout.timeout(15) do
      2.times { ready.pop }
      2.times { proceed << true }
      threads.map(&:value)
    end

    expect(outcomes.count { |result| result.is_a?(AlumniCsvImport::Result) && result.created == 1 }).to eq(1)
    expect(outcomes.count { |result| result.is_a?(AlumniCsvImport::StalePreview) }).to eq(1)
    expect(Alumnus.where(name: name).count).to eq(1)
  ensure
    threads&.each { |thread| thread.kill if thread.alive? }
    threads&.each(&:join)
    # Clean up only this example's synthetic record, never the whole database.
    Alumnus.where(name: name).destroy_all if name
  end
end
