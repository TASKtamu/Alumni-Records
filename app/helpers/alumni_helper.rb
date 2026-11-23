require "uri"

module AlumniHelper
  # T5-23: Alumni LinkedIn Hyperlink
  # Prepares a safe LinkedIn destination for the directory and details page.
  # Trims whitespace and adds HTTPS when needed without changing stored data.
  # Returns nil for missing, malformed, non-HTTP(S), non-LinkedIn, or credential URLs.
  def linkedin_profile_url(value)
    address = value.to_s.strip
    return if address.empty?

    address = "https://#{address}" unless URI.parse(address).scheme
    uri = URI.parse(address)
    # URI.split preserves an empty credential section that URI.parse discards.
    return unless %w[ http https ].include?(uri.scheme) && URI.split(address)[1].nil?

    host = uri.host&.downcase
    return unless host == "linkedin.com" || host&.end_with?(".linkedin.com")

    uri.to_s
  rescue URI::InvalidURIError
    nil
  end

  # T5-7: Builds the clickable column header for sorting alumni records,
  # similar to sorting by a column in a file browser. Each click moves the
  # column one step along: unsorted, then ascending, then descending, then back
  # to chronological (insertion) order.
  def sortable_alumni_header(label, column)
    active = @sort == column
    descending = active && @dir == "desc"

    target_sort, target_dir =
      if descending
        [ nil, nil ]
      elsif active
        [ column, "desc" ]
      else
        [ column, nil ]
      end

    link_params = request.query_parameters.merge(sort: target_sort, dir: target_dir).compact

    link_to alumni_path(link_params) do
      next label unless active

      "#{label} #{descending ? "▼" : "▲"}"
    end
  end

  # T5-25: Label and value pairs for the sidebar, leaving out anything blank.
  # T5-24: This is how executives reveal hidden fields, so it lists every field
  # the viewer is allowed to read rather than only the directory columns.
  def alumnus_panel_details(alumnus, field_definitions)
    values = built_in_values(alumnus).except(*restricted_fields)

    built_in = values.map { |key, value| [ HiddenField::BUILT_IN_FIELDS.fetch(key), value ] }
    custom = field_definitions.map { |field| [ field.label, alumnus.custom_value(field.key) ] }

    (built_in + custom).select { |_label, value| value.present? }
  end

  # T5-24: Display value of each built-in field, keyed as in HiddenField.
  def built_in_values(alumnus)
    {
      "email" => alumnus.email,
      "linkedin_url" => alumnus.linkedin_url,
      "company" => alumnus.company,
      "role" => alumnus.role,
      "tags" => alumnus.tags.map(&:name).join(", "),
      "years_involved" => alumnus.years_involved
    }
  end

  # T5-24: One toggleable column in the Manage Fields preview. kind is
  # "built_in" or "custom"; hidden says, per audience, whether it is left out.
  PreviewColumn = Data.define(:id, :kind, :key, :label, :hidden)

  def directory_preview_columns(field_definitions, hidden_keys)
    built_in = HiddenField::BUILT_IN_FIELDS.map do |key, label|
      hidden = HiddenField::AUDIENCES.to_h { |audience| [ audience, hidden_keys[audience].include?(key) ] }
      PreviewColumn.new(id: "built_in_#{key}", kind: "built_in", key: key, label: label, hidden: hidden)
    end
    custom = field_definitions.map do |field|
      hidden = { "member" => field.executive_only?, "executive" => !field.shown_to_executives? }
      PreviewColumn.new(id: "custom_#{field.key}", kind: "custom", key: field.key, label: field.label, hidden: hidden)
    end

    built_in + custom
  end

  def preview_value(alumnus, column)
    column.kind == "custom" ? alumnus.custom_value(column.key) : built_in_values(alumnus)[column.key]
  end

  # T5-24: Whether the table on this page includes a built-in column.
  def column?(key)
    @hidden_columns.exclude?(key)
  end

  def any_alumni_filters_applied?
    @name_filter.present? || @company_filter.present? || @role_filter.present? || @tag_filter.present?
  end
end
