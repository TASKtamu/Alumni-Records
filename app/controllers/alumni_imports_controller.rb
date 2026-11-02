class AlumniImportsController < ApplicationController
  before_action :require_sign_in
  before_action :prevent_caching
  around_action :silence_import_queries
  rescue_from AlumniCsvImport::Error, with: :invalid_import

  def new
    session.delete(:alumni_import_nonce)
  end

  def upload
    @state = { "source" => AlumniCsvImport.parse(params[:file]),
               "expires_at" => AlumniCsvImport::TOKEN_LIFETIME.from_now.to_i }
    @import = AlumniCsvImport.new(@state["source"])
    @state["mapping"] = @import.mapping
    render_mapping
  end

  def mapping
    load_state
    @import = build_import
    render_mapping
  end

  def preview
    load_state
    if @state["stage"] == "mapping"
      @state["mapping"] = mapping_params
    end
    @state["decisions"] = decision_params
    @import = build_import
    begin
      render_preview
    rescue AlumniCsvImport::Error => error
      @errors = error.errors
      render_mapping(status: :unprocessable_content)
    end
  end

  def confirm
    load_state
    raise AlumniCsvImport::Error, "Review the CSV before confirming." unless @state["stage"] == "preview"

    @import = build_import
    begin
      choices_submitted = params.key?(:decisions) || params[:review_choices_submitted] == "1"
      if choices_submitted && comparable_choices(decision_params) != comparable_choices(@state["decisions"])
        @state["decisions"] = decision_params
        @import = build_import
        @review_notice = "Your choices have been updated. Check the preview below, then confirm when you are ready."
        return render_preview
      end
      result = @import.confirm!(@state["snapshot"])
    rescue AlumniCsvImport::StalePreview => error
      @errors = error.errors + [ "Nothing was imported. Choices were reset; review the refreshed values and choose actions again." ]
      @state["decisions"] = {}
      @import = build_import
      begin
        return render_preview(status: :conflict)
      rescue AlumniCsvImport::Error => mapping_error
        @errors.concat(mapping_error.errors)
        return render_mapping(status: :conflict)
      end
    rescue AlumniCsvImport::Error => error
      @errors = error.errors + [ "Nothing was imported. Correct the CSV or choices and review again." ]
      return render_preview(status: :unprocessable_content)
    end
    session.delete(:alumni_import_nonce)
    redirect_to alumni_path, notice: result.message, status: :see_other
  end

  def cancel
    load_state
    session.delete(:alumni_import_nonce)
    redirect_to alumni_path, notice: "Import canceled. No records changed.", status: :see_other
  end

  private

  def prevent_caching
    response.headers["Cache-Control"] = "no-store"
  end

  def silence_import_queries(&action)
    # SQL debug logs would otherwise contain decoded CSV values and email matches.
    ActiveRecord::Base.logger.silence(&action)
  end

  def load_state
    # Source and token are accepted only in POST bodies, never in URLs.
    @state = AlumniCsvImport.open(request.request_parameters["import_token"],
                                  user_id: current_user.id, nonce: session[:alumni_import_nonce])
  end

  def build_import
    AlumniCsvImport.new(@state["source"], mapping: @state["mapping"], decisions: @state["decisions"] || {})
  end

  def mapping_params
    submitted = params[:mapping]
    raise AlumniCsvImport::Error, "Choose a destination for every column." unless submitted.is_a?(ActionController::Parameters)

    @state["source"]["headers"].each_index.to_h do |index|
      choice = submitted[index.to_s]
      raise AlumniCsvImport::Error, "Choose a destination for column #{index + 1}." unless choice.is_a?(ActionController::Parameters)
      [ index.to_s, choice.permit(:destination, :label).to_h ]
    end
  end

  def decision_params
    submitted = params[:decisions]
    return {} if submitted.nil?
    raise AlumniCsvImport::Error, "Invalid review choices." unless submitted.is_a?(ActionController::Parameters)

    submitted.permit(:duplicates, :without_email, rows: @state["source"]["rows"].map { |row| row["number"].to_s }).to_h
  end

  def issue_token(stage)
    @state["stage"] = stage
    nonce = SecureRandom.hex(16)
    @import_token = AlumniCsvImport.seal(@state, user_id: current_user.id, nonce: nonce)
    session[:alumni_import_nonce] = nonce
  end

  def comparable_choices(choices)
    {
      "duplicates" => choices.fetch("duplicates", "skip"),
      "without_email" => [ true, "1" ].include?(choices["without_email"]),
      "rows" => choices.fetch("rows", {}).reject { |_number, action| action.blank? || action == "create" }
    }
  end

  def render_mapping(status: :ok)
    @state.delete("snapshot")
    issue_token("mapping")
    render :mapping, status: status
  end

  def render_preview(status: :ok)
    @review = @import.review
    @state["decisions"] = @import.decisions
    @state["snapshot"] = @review.snapshot
    issue_token("preview")
    render :preview, status: @review.errors.any? ? :unprocessable_content : status
  end

  def invalid_import(error)
    session.delete(:alumni_import_nonce)
    @errors = error.errors + [ "Nothing was imported. Upload the CSV again." ]
    render :new, status: :unprocessable_content
  end
end
