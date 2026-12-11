
tools = [
    {
        "type": "function",
        "function": {
            "name": "get_total_collisions",
            "description": "Retrieves the total number of recorded collisions in the RSHMS 2025 Great Britain dataset.",
            "parameters": {
                "type": "object",
                "properties": {},
                "required": []
            }
        }
    },
    {
    "type": "function",
    "function": {
        "name": "get_hotspots",
        "description": "Retrieves the top collision hotspot locations in the RSHMS 2025 Great Britain dataset. By default, returns 5 records. The user can request a different number.",
        "parameters": {
            "type": "object",
            "properties": {},
            "required": []
        }
    }
},
    {
    "type": "function",
    "function": {
        "name": "get_severity_summary",
        "description": "Retrieves the number of collisions grouped by severity in the RSHMS 2025 Great Britain dataset.",
        "parameters": {
            "type": "object",
            "properties": {},
            "required": []
        }
    }    
},
{
    "type": "function",
    "function":
    {
        "name": "get_collision_summary",
        "description": "Retrieves the collisions summary in the RSHMS 2025 Great Britain dataset.",
        "parameters":
        {
            "type": "object",
            "properties": {},
            "required": []
        }
    }
}
,
{
    "type": "function",
    "function":
    {
        "name": "get_road_conditions",
        "description": "Retrieves road conditions in the RSHMS 2025 Great Britain dataset.",
        "parameters":
        {
            "type": "object",
            "properties": {},
            "required": []
        }
    }
}
,
{
    "type": "function",
    "function":
    {
        "name": "get_vehicle_summary",
        "description": "Retrieves get_vehicle_summary in the RSHMS 2025 Great Britain dataset.",
        "parameters":
        {
            "type": "object",
            "properties": {},
            "required": []
        }
    }
}
]
