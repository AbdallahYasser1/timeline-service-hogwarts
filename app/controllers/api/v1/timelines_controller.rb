class Api::V1::TimelinesController < ApplicationController
  def show
    @storage = TimelineStorage::Factory.create
    timeline = @storage.get_timeline(params[:user_id], params[:limit]&.to_i || 20)
    render json: timeline
  rescue => e
    render json: { error: e.message }, status: :bad_request
  end
end
