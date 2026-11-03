# T5-24: Saves which fields appear in the alumni directory for members and for
# executives. The choice is made on the preview at the top of Manage Fields.
class DirectoryColumnsController < ApplicationController
  before_action :require_sign_in

  def update
    HiddenField.apply(selection)

    redirect_to field_definitions_path, notice: "Directory columns were updated.", status: :see_other
  end

  private
    def selection
      HiddenField::AUDIENCES.select { |audience| params.key?(audience) }.to_h do |audience|
        [ audience, {
          built_in: Array(params.dig(audience, :built_in)),
          custom: Array(params.dig(audience, :custom))
        } ]
      end
    end
end
