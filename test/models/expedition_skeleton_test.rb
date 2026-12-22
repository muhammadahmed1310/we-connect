require "test_helper"

class ExpeditionSkeletonTest < ActiveSupport::TestCase
  setup do
    @group = Expedition.create!(
      name: "Group",
      expedition_type: "Group",
      expedition_phase_type: "Kick-off",
      start_date: Date.current,
      end_date: Date.current + 30,
      is_skeleton: true
    )
    phase = @group.expedition_phases.create!(name: "Kick-off")
    @group.activities.create!(name: "Complete project plan", expedition_phase: phase)
  end

  test "finds an existing skeleton by type name" do
    assert_equal @group, Expedition.find_skeleton("group")
    assert_equal @group, Expedition.ensure_skeleton_for!("Group")
  end

  test "creates a missing Immersion skeleton from the Group template" do
    skeleton = Expedition.ensure_skeleton_for!("Immersion")

    assert skeleton.is_skeleton?
    assert_equal "Immersion", skeleton.name
    assert_equal "Immersion", skeleton.expedition_type
    assert_equal ["Kick-off"], skeleton.expedition_phases.pluck(:name)
    assert_equal ["Complete project plan"], skeleton.activities.pluck(:name)
    assert_equal skeleton, Expedition.ensure_skeleton_for!("Immersion")
  end

  test "batch upload clones the Immersion skeleton" do
    expedition = ExpeditionParsing.create_or_update_expedition(
      {
        name: "Immersion Pilot",
        expedition_type: "Immersion",
        expedition_phase_type: "Kick-off",
        start_date: Date.current,
        end_date: Date.current + 10,
        funded_amount: 100,
        location: "Online"
      },
      nil,
      [],
      []
    )

    assert_equal "Immersion", expedition.expedition_type
    assert_equal false, expedition.is_skeleton
    assert_equal ["Complete project plan"], expedition.activities.pluck(:name)
  end
end
