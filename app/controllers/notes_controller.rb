# T5-25: Adds, edits, and deletes notes from the alumnus sidebar. Notes are found
# through their alumnus so a note can only be reached under the record it belongs to.
class NotesController < ApplicationController
  before_action :require_sign_in
  before_action :set_alumnus
  before_action :set_note, only: %i[ edit update destroy ]

  def create
    @note = @alumnus.notes.new(note_params)

    if @note.save
      redirect_to @alumnus, status: :see_other
    else
      render :form, status: :unprocessable_content
    end
  end

  def edit
    render :form
  end

  def update
    if @note.update(note_params)
      redirect_to @alumnus, status: :see_other
    else
      render :form, status: :unprocessable_content
    end
  end

  def destroy
    @note.destroy!
    redirect_to @alumnus, status: :see_other
  end

  private
    def set_alumnus
      @alumnus = Alumnus.find(params.expect(:alumnus_id))
    end

    def set_note
      @note = @alumnus.notes.find(params.expect(:id))
    end

    def note_params
      params.expect(note: [ :body ])
    end
end
