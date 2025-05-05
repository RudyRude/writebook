module ExportJobs
  class BaseExportJob
    include Sidekiq::Worker
    sidekiq_options queue: 'exports', retry: 3

    def perform(export_id)
      @export = Export.find_by(id: export_id)
      
      unless @export
        logger.error "Export with ID #{export_id} not found"
        return
      end
      
      # Check if the export is already completed or failed
      if @export.completed? || @export.failed?
        logger.info "Export #{export_id} is already in #{@export.status} state"
        return
      end
      
      # Initialize the export service
      @export_service = ExportService.new
      
      # Process the export
      process_export
    rescue => e
      logger.error "Error processing export #{export_id}: #{e.message}"
      logger.error e.backtrace.join("\n")
      @export&.mark_as_failed(e.message)
    end
    
    private
    
    def process_export
      raise NotImplementedError, "Subclasses must implement process_export"
    end
    
    def update_progress(percentage)
      @export.update_progress(percentage)
    end
  end
end