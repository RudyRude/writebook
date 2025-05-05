# frozen_string_literal: true

module AuthenticationHelpers
  # Sign in a user for controller specs
  def sign_in_user(user = nil)
    user ||= create(:user)
    sign_in user
    user
  end

  # Sign in a user for system specs
  def system_sign_in(user = nil)
    user ||= create(:user)
    visit new_user_session_path
    fill_in 'Email', with: user.email
    fill_in 'Password', with: user.password
    click_button 'Log in'
    user
  end

  # Sign in an admin user
  def sign_in_admin
    admin = create(:user, :admin)
    sign_in admin
    admin
  end

  # Sign in an admin user for system specs
  def system_sign_in_admin
    admin = create(:user, :admin)
    visit new_user_session_path
    fill_in 'Email', with: admin.email
    fill_in 'Password', with: admin.password
    click_button 'Log in'
    admin
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers, type: :controller
  config.include AuthenticationHelpers, type: :request
  config.include AuthenticationHelpers, type: :system
end