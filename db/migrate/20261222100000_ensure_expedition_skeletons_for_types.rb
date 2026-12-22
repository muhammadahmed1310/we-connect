class EnsureExpeditionSkeletonsForTypes < ActiveRecord::Migration[7.1]
  def up
    return unless table_exists?(:expeditions) && table_exists?(:choices) && table_exists?(:choice_items)

    Expedition.reset_column_information

    type_names = []
    choice = Choice.find_by(name: 'expedition_type')
    type_names.concat(choice.choice_items.pluck(:name)) if choice
    type_names.concat(Expedition.distinct.pluck(:expedition_type))

    type_names.map { |name| name.to_s.strip }.reject(&:blank?).uniq.each do |type_name|
      Expedition.ensure_skeleton_for!(type_name)
    rescue StandardError => e
      say "Skipped skeleton for '#{type_name}': #{e.message}"
    end
  end

  def down
    # Keep generated skeletons; expeditions may already have been cloned from them.
  end
end
