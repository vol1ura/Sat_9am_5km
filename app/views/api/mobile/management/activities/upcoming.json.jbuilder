json.array! @activities do |activity|
  json.call activity, :id, :date
  json.event activity.event, :id, :name, :town
  json.role @roles_by_activity_id.fetch(activity.id)
end
