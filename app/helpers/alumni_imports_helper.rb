module AlumniImportsHelper
  def import_action_label(action, existing: true)
    return "Add as new" if action == "create"
    return "Don't add" if action == "skip" && !existing

    AlumniCsvImport::DUPLICATE_CHOICES.key(action)
  end

  def import_action_explanation(action)
    case action
    when "skip" then "Keep the existing record exactly as it is."
    when "append" then "Add details only where the directory is empty. Keep everything already filled in."
    when "overwrite" then "Replace existing details with values from this CSV. Blank CSV cells never erase anything."
    end
  end

  def import_comparison_rows(entry)
    built_ins = entry.attributes.map { |key, value| [ key.humanize, entry.record&.public_send(key), value ] }
    custom = entry.custom_values.map do |key, value|
      field = (@import.fields + @import.proposed_fields).find { |definition| definition.key == key }
      [ field&.label, entry.record&.custom_value(key), value ]
    end
    (built_ins + custom).map do |label, saved, incoming|
      keep_saved = entry.action == "skip" || incoming.blank? || (entry.action == "append" && saved.present?)
      [ label, saved, incoming, keep_saved ? saved : incoming ]
    end
  end
end
