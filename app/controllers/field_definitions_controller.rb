# T5-26: Lets TASK executives add extra fields to the alumni record, such as
# "Phone Number", without a developer and without a deploy. Managing fields is
# an executive action, so every action here requires signing in.
class FieldDefinitionsController < ApplicationController
  before_action :require_sign_in
  before_action :set_field_definition, only: %i[ edit update destroy ]

  def index
    @field_definitions = FieldDefinition.ordered
    # T5-24: For the directory preview.
    @hidden_keys = HiddenField::AUDIENCES.index_with { |audience| HiddenField.keys_for(audience) }
    @preview_alumni = Alumnus.sorted_by("name").includes(:tags).limit(5)
  end

  def new
    @field_definition = FieldDefinition.new
  end

  def edit
  end

  def create
    @field_definition = FieldDefinition.new(field_definition_params)

    if @field_definition.save
      redirect_to field_definitions_path,
                  notice: "\"#{@field_definition.label}\" was added to the alumni record."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @field_definition.update(field_definition_params)
      redirect_to field_definitions_path,
                  notice: "\"#{@field_definition.label}\" was updated.",
                  status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    label = @field_definition.label
    @field_definition.destroy!

    redirect_to field_definitions_path,
                notice: "\"#{label}\" was deleted, along with the values stored under it.",
                status: :see_other
  end

  private
    def set_field_definition
      @field_definition = FieldDefinition.find(params.expect(:id))
    end

    # :key is deliberately missing. It is derived from the label when the field
    # is created and never changes, because stored values are keyed by it.
    def field_definition_params
      params.expect(field_definition: [ :label, :field_type, :visibility ])
    end
end
