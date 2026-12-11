from src.database.chatbot_repository import (
    get_total_collisions,
    get_severity_summary,
    get_hotspots,
    get_collision_summary,
    get_road_conditions,
    get_vehicle_summary
)

available_functions = {
    "get_total_collisions": get_total_collisions,
    "get_severity_summary": get_severity_summary,
    "get_hotspots": get_hotspots,
    "get_collision_summary": get_collision_summary,
    "get_road_conditions":get_road_conditions,
    "get_vehicle_summary":get_vehicle_summary
}