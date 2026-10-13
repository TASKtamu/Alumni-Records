module AlumniHelper
  # T5-7: Builds the clickable column header for sorting alumni records
  # alphabetically, similar to sorting by a column in a file browser.
  # Clicking the active column again reverts to chronological (insertion)
  # order rather than reversing the sort.
  def sortable_alumni_header(label, column)
    active = @sort == column
    target_sort = active ? nil : column
    link_params = request.query_parameters.merge(sort: target_sort).compact

    link_to alumni_path(link_params) do
      active ? "#{label} ▲" : label
    end
  end

  def any_alumni_filters_applied?
    @name_filter.present? || @company_filter.present? || @role_filter.present? || @tag_filter.present?
  end
end
