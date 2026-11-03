# T5-13: Lets TASK executives create tags and assign them to alumni. Anyone may
# view the tags; changing them requires signing in.
class TagsController < ApplicationController
  # T5-24: This page is built around tags, so hiding them closes it to members.
  before_action :require_sign_in, unless: -> { action_name == "index" && restricted_fields.exclude?("tags") }
  before_action :set_tag, only: %i[ edit update destroy ]

  # The Manage Tags workspace: pick a tag, then click alumni to add or remove it.
  def index
    @tags = Tag.alphabetical.includes(:taggings)
    @tag = Tag.new
    @selected_tag = Tag.find_by(id: params[:tag_id])
    @query = params[:q]
    @alumni = Alumnus.search(@query, excluding: restricted_fields).sorted_by("name").includes(:tags)
    @taggings_by_alumnus_id = @selected_tag ? @selected_tag.taggings.index_by(&:alumnus_id) : {}
  end

  def new
    @tag = Tag.new
  end

  def edit
  end

  def create
    @tag = Tag.new(tag_params)

    if @tag.save
      redirect_to tags_path(tag_id: @tag.id), notice: "Tag was successfully created. Select alumni below to add it."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @tag.update(tag_params)
      redirect_to tags_path(tag_id: @tag.id), notice: "Tag was successfully updated.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @tag.destroy!
    redirect_to tags_path, notice: "Tag was successfully deleted.", status: :see_other
  end

  private
    def set_tag
      @tag = Tag.find(params.expect(:id))
    end

    def tag_params
      params.expect(tag: [ :name ])
    end
end
