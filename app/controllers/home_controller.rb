# frozen_string_literal: true

class HomeController < ApplicationController
  skip_before_action :authenticate_user!, only: [:index]

  def index
    if user_signed_in?
      @owned_books = current_user.books.order(updated_at: :desc).limit(5)
      @accessible_books = current_user.accessible_books.order(updated_at: :desc).limit(5)
      @recent_books = Book.accessible_by(current_user).order(updated_at: :desc).limit(10)
    else
      @public_books = Book.public_books.order(updated_at: :desc).limit(10)
    end
  end
end