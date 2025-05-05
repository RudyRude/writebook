# frozen_string_literal: true

class ApplicationController < ActionController::Base
  before_action :authenticate_user!
  before_action :configure_permitted_parameters, if: :devise_controller?

  rescue_from ActiveRecord::RecordNotFound, with: :not_found
  rescue_from ActionController::InvalidAuthenticityToken, with: :invalid_authenticity_token

  protected

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up, keys: [:username])
    devise_parameter_sanitizer.permit(:account_update, keys: [:username])
  end

  def not_found
    respond_to do |format|
      format.html { render file: "#{Rails.root}/public/404.html", status: :not_found }
      format.json { render json: { error: 'Resource not found' }, status: :not_found }
      format.js { render json: { error: 'Resource not found' }, status: :not_found }
    end
  end

  def invalid_authenticity_token
    respond_to do |format|
      format.html { redirect_to root_path, alert: 'Your session has expired. Please try again.' }
      format.json { render json: { error: 'Your session has expired' }, status: :unprocessable_entity }
      format.js { render json: { error: 'Your session has expired' }, status: :unprocessable_entity }
    end
  end

  # Authorization helpers
  def authorize_book_access!(book, required_role = nil)
    unless book.accessible_by?(current_user)
      flash[:alert] = 'You do not have access to this book'
      redirect_to root_path
      return
    end

    if required_role && book.role_for(current_user) != required_role && book.role_for(current_user) != :owner
      flash[:alert] = "You need #{required_role} access to perform this action"
      redirect_to book_path(book)
      return
    end
  end

  def authorize_book_owner!(book)
    unless book.owner_id == current_user.id
      flash[:alert] = 'Only the book owner can perform this action'
      redirect_to book_path(book)
    end
  end

  def authorize_admin!
    unless current_user.admin?
      flash[:alert] = 'You need to be an admin to access this page'
      redirect_to root_path
    end
  end
end
