# T5-24: Saves which fields appear in the alumni directory. The choice is made
# on the preview at the top of Manage Fields.
class DirectoryColumnsController < ApplicationController
  before_action :require_sign_in

  def update
    HiddenField.show_only(
      built_in_keys: Array(params[:built_in]),
      custom_keys: Array(params[:custom])
    )

    redirect_to field_definitions_path, notice: "Directory columns were updated.", status: :see_other
  end
end
