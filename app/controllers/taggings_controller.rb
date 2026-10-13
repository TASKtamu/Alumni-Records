# T5-13: Adds or removes one tag on one alumnus from the Manage Tags page.
class TaggingsController < ApplicationController
  before_action :require_sign_in
  before_action :set_tag

  def create
    alumnus = Alumnus.find(params.expect(:alumnus_id))
    @tag.taggings.find_or_create_by!(alumnus: alumnus)
    redirect_back_or_to tags_path(tag_id: @tag.id), status: :see_other
  end

  def destroy
    @tag.taggings.find_by(id: params[:id])&.destroy
    redirect_back_or_to tags_path(tag_id: @tag.id), status: :see_other
  end

  private
    def set_tag
      @tag = Tag.find(params.expect(:tag_id))
    end
end
