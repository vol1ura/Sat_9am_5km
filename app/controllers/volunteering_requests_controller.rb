# frozen_string_literal: true

class VolunteeringRequestsController < ApplicationController
  rescue_from CanCan::AccessDenied, with: :access_denied

  before_action :authenticate_user!
  before_action :set_volunteering_request, only: %i[accept reject destroy]

  def create
    activity = Activity.find(params.expect(:activity_id))
    raise VolunteeringRequests::Failure, :not_available if staff_for?(activity)
    raise VolunteeringRequests::Failure, :no_athlete unless current_user.athlete

    VolunteeringRequests::Create.call(
      activity: activity,
      athlete: current_user.athlete,
      role: params[:role],
      comment: params[:comment],
    )
    redirect_back_or_to roster_path(activity), notice: t('.success')
  rescue VolunteeringRequests::Failure => e
    redirect_back_or_to roster_path(activity), alert: e.message
  end

  def destroy
    raise VolunteeringRequests::Failure, :no_athlete unless current_user.athlete

    VolunteeringRequests::Withdraw.call @volunteering_request, athlete: current_user.athlete
    redirect_back_or_to roster_path(@volunteering_request.activity), notice: t('.success')
  rescue VolunteeringRequests::Failure => e
    redirect_back_or_to roster_path(@volunteering_request.activity), alert: e.message
  end

  def accept
    authorize! :manage, @volunteering_request
    VolunteeringRequests::Accept.call @volunteering_request, reviewer: current_user
    redirect_back_or_to roster_path(@volunteering_request.activity), notice: t('.success')
  rescue VolunteeringRequests::Failure => e
    redirect_back_or_to roster_path(@volunteering_request.activity), alert: e.message
  end

  def reject
    authorize! :manage, @volunteering_request
    VolunteeringRequests::Reject.call @volunteering_request, reviewer: current_user
    redirect_back_or_to roster_path(@volunteering_request.activity), notice: t('.success')
  rescue VolunteeringRequests::Failure => e
    redirect_back_or_to roster_path(@volunteering_request.activity), alert: e.message
  end

  private

  def set_volunteering_request
    @volunteering_request = VolunteeringRequest.find params.expect(:id)
  end

  def staff_for?(activity)
    can?(:manage, VolunteeringRequest.new(activity:)) || can?(:create, Volunteer.new(activity:))
  end

  def roster_path(activity)
    volunteering_event_path(activity.event.code_name, activity_id: activity.id)
  end
end
