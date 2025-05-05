# frozen_string_literal: true

class AdminController < ApplicationController
  before_action :authorize_admin!

  def index
    @user_count = User.count
    @book_count = Book.count
    @chapter_count = Chapter.count
    @storage_size = calculate_storage_size
  end

  def users
    @users = User.all.order(:username)
  end

  def books
    @books = Book.all.includes(:owner).order(updated_at: :desc)
  end

  def toggle_admin
    @user = User.find(params[:id])
    
    # Prevent removing admin status from yourself
    if @user == current_user
      redirect_to admin_users_path, alert: 'You cannot remove your own admin status.'
      return
    end
    
    @user.update(is_admin: !@user.is_admin)
    
    redirect_to admin_users_path, notice: "Admin status for #{@user.username} was successfully #{@user.is_admin? ? 'granted' : 'revoked'}."
  end

  def system_info
    @ruby_version = RUBY_VERSION
    @rails_version = Rails::VERSION::STRING
    @environment = Rails.env
    @database_adapter = ActiveRecord::Base.connection.adapter_name
    @database_size = calculate_database_size
    @storage_size = calculate_storage_size
    @uptime = calculate_uptime
    @load_average = calculate_load_average
  end

  def storage_stats
    @books = Book.all.includes(:owner, :chapters)
    
    # Calculate storage usage per book
    @book_storage = @books.map do |book|
      book_dir = File.join(FileStorageService::BOOKS_ROOT, book.uuid)
      
      # Skip if directory doesn't exist
      next unless Dir.exist?(book_dir)
      
      # Calculate size
      size = calculate_directory_size(book_dir)
      
      {
        book: book,
        size: size,
        human_size: number_to_human_size(size),
        chapter_count: book.chapters.count,
        asset_count: Dir.glob(File.join(book_dir, 'assets', '*')).count
      }
    end.compact.sort_by { |b| -b[:size] }
    
    @total_size = @book_storage.sum { |b| b[:size] }
    @total_human_size = number_to_human_size(@total_size)
  end

  private

  def calculate_storage_size
    return 0 unless Dir.exist?(FileStorageService::BOOKS_ROOT)
    calculate_directory_size(FileStorageService::BOOKS_ROOT)
  end

  def calculate_directory_size(directory)
    size = 0
    
    Dir.glob(File.join(directory, '**', '*')) do |file|
      size += File.size(file) if File.file?(file)
    end
    
    size
  end

  def calculate_database_size
    case ActiveRecord::Base.connection.adapter_name
    when 'SQLite'
      db_file = ActiveRecord::Base.connection.instance_variable_get('@config')[:database]
      File.size(db_file) rescue 0
    else
      0 # For other databases, we would need specific queries
    end
  end

  def calculate_uptime
    if File.exist?('/proc/uptime')
      uptime_seconds = File.read('/proc/uptime').split.first.to_f
      days = (uptime_seconds / 86400).floor
      hours = ((uptime_seconds % 86400) / 3600).floor
      minutes = ((uptime_seconds % 3600) / 60).floor
      "#{days} days, #{hours} hours, #{minutes} minutes"
    else
      'Unknown'
    end
  rescue
    'Unknown'
  end

  def calculate_load_average
    if File.exist?('/proc/loadavg')
      File.read('/proc/loadavg').split[0..2].join(', ')
    else
      'Unknown'
    end
  rescue
    'Unknown'
  end

  def number_to_human_size(size)
    units = ['B', 'KB', 'MB', 'GB', 'TB']
    
    return '0 B' if size == 0
    
    exp = (Math.log(size) / Math.log(1024)).to_i
    exp = units.size - 1 if exp > units.size - 1
    
    converted = size.to_f / (1024 ** exp)
    
    "#{converted.round(2)} #{units[exp]}"
  end
end