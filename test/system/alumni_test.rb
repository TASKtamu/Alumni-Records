require "application_system_test_case"

class AlumniTest < ApplicationSystemTestCase
  setup do
    @alumnus = alumni(:one)
  end

  test "visiting the index" do
    visit alumni_url
    assert_selector "h1", text: "Alumni"
  end

  test "should create alumnus" do
    visit alumni_url
    click_on "New alumnus"

    fill_in "Company", with: @alumnus.company
    fill_in "Name", with: @alumnus.name
    fill_in "Role", with: @alumnus.role
    click_on "Create Alumnus"

    assert_text "Alumnus was successfully created"
    click_on "Back"
  end

  test "should update Alumnus" do
    visit alumnus_url(@alumnus)
    click_on "Edit this alumnus", match: :first

    fill_in "Company", with: @alumnus.company
    fill_in "Name", with: @alumnus.name
    fill_in "Role", with: @alumnus.role
    click_on "Update Alumnus"

    assert_text "Alumnus was successfully updated"
    click_on "Back"
  end

  test "should destroy Alumnus" do
    visit alumnus_url(@alumnus)
    click_on "Destroy this alumnus", match: :first

    assert_text "Alumnus was successfully destroyed"
  end
end
