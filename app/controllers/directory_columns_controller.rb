# T5-24: Lets TASK executives choose which fields appear in the alumni directory.
class DirectoryColumnsController < ApplicationController
  before_action :require_sign_in

  def edit
    @hidden_keys = HiddenField.keys
    @field_definitions = FieldDefinition.ordered
  end

  def update
    HiddenField.show_only(
      built_in_keys: Array(params[:built_in]),
      custom_keys: Array(params[:custom])
    )

    redirect_to alumni_path, notice: "Directory columns were updated.", status: :see_other
  end
end
