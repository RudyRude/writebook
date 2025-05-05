# frozen_string_literal: true

class BooksController < ApplicationController
  before_action :set_book, only: [:show, :edit, :update, :destroy, :access_control]
  before_action -> { authorize_book_access!(@book) }, only: [:show]
  before_action -> { authorize_book_access!(@book, :editor) }, only: [:edit, :update]
  before_action -> { authorize_book_owner!(@book) }, only: [:destroy, :access_control]

  def index
    @owned_books = current_user.books.order(updated_at: :desc)
    @accessible_books = current_user.accessible_books.order(updated_at: :desc)
  end

  def show
    @chapters = @book.chapters.ordered
    @markdown_service = MarkdownService.new
  end

  def new
    @book = Book.new
  end

  def create
    @book_service = BookService.new
    @book = @book_service.create_book(book_params, current_user)

    if @book
      redirect_to @book, notice: 'Book was successfully created.'
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    @book_service = BookService.new
    
    if @book_service.update_book(@book, book_params, current_user)
      redirect_to @book, notice: 'Book was successfully updated.'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @book_service = BookService.new
    
    if @book_service.delete_book(@book, current_user)
      redirect_to books_path, notice: 'Book was successfully deleted.'
    else
      redirect_to @book, alert: 'Failed to delete book.'
    end
  end

  def access_control
    @book_accesses = @book.book_accesses.includes(:user)
    @users = User.where.not(id: [@book.owner_id] + @book_accesses.pluck(:user_id))
  end

  def grant_access
    @book = Book.find(params[:book_id])
    authorize_book_owner!(@book)
    
    @book_service = BookService.new
    user = User.find(params[:user_id])
    role = params[:role]
    
    if @book_service.grant_access(@book, user, role, current_user)
      redirect_to access_control_book_path(@book), notice: "Access granted to #{user.username}."
    else
      redirect_to access_control_book_path(@book), alert: 'Failed to grant access.'
    end
  end

  def revoke_access
    @book = Book.find(params[:book_id])
    authorize_book_owner!(@book)
    
    @book_service = BookService.new
    user = User.find(params[:user_id])
    
    if @book_service.revoke_access(@book, user, current_user)
      redirect_to access_control_book_path(@book), notice: "Access revoked from #{user.username}."
    else
      redirect_to access_control_book_path(@book), alert: 'Failed to revoke access.'
    end
  end

  def change_access
    @book = Book.find(params[:book_id])
    authorize_book_owner!(@book)
    
    @book_service = BookService.new
    user = User.find(params[:user_id])
    role = params[:role]
    
    if @book_service.change_access_role(@book, user, role, current_user)
      redirect_to access_control_book_path(@book), notice: "Access role changed for #{user.username}."
    else
      redirect_to access_control_book_path(@book), alert: 'Failed to change access role.'
    end
  end

  private

  def set_book
    @book = Book.find(params[:id])
  end

  def book_params
    params.require(:book).permit(:title, :description, :is_public)
  end
end