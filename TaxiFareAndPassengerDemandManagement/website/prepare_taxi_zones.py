from pathlib import Path
from io import BytesIO
from zipfile import ZipFile
import json

import shapefile
from pyproj import CRS, Transformer


# Find the ZIP and output file inside website/data.
base = Path(__file__).resolve().parent

zip_path = base / "data" / "taxi_zones.zip"
output_path = base / "data" / "taxi_zones.geojson"


if not zip_path.is_file():
    raise FileNotFoundError(
        f"Taxi zone ZIP not found: {zip_path}"
    )


with ZipFile(zip_path) as archive:

    names = archive.namelist()

    def get_file(extension):
        """Read a required shapefile component."""

        matches = [
            name for name in names
            if name.lower().endswith(extension)
        ]

        if len(matches) != 1:
            raise ValueError(
                f"Expected one {extension} file in the ZIP; "
                f"found {len(matches)}."
            )

        return archive.read(matches[0])


    # Read the original coordinate system.
    projection_text = get_file(".prj").decode(
        "utf-8-sig"
    ).strip()

    source_crs = CRS.from_wkt(projection_text)

    # Convert the coordinates into longitude and latitude.
    transform = Transformer.from_crs(
        source_crs,
        CRS.from_epsg(4326),
        always_xy=True
    )


    # Read the zone shapes and their details.
    reader = shapefile.Reader(
        shp=BytesIO(get_file(".shp")),
        shx=BytesIO(get_file(".shx")),
        dbf=BytesIO(get_file(".dbf")),
        encoding="utf-8"
    )


    def convert_coordinates(value):
        """Convert the coordinates of each zone boundary."""

        if (
            len(value) >= 2
            and isinstance(value[0], (int, float))
        ):
            longitude, latitude = transform.transform(
                value[0],
                value[1]
            )

            if not (
                -75 < longitude < -72
                and 39 < latitude < 42
            ):
                raise ValueError(
                    "Coordinate is outside the NYC region: "
                    f"{longitude}, {latitude}"
                )

            return [longitude, latitude]

        return [
            convert_coordinates(part)
            for part in value
        ]


    features = []

    for item in reader.iterShapeRecords():

        properties = item.record.as_dict()

        location_id = next(
            (
                value
                for key, value in properties.items()
                if key.lower().replace("_", "") == "locationid"
            ),
            None
        )

        if location_id is None:
            raise ValueError(
                "The shapefile has no LocationID field."
            )

        original_geometry = item.shape.__geo_interface__

        if original_geometry["type"] not in (
            "Polygon",
            "MultiPolygon"
        ):
            raise ValueError(
                "Unexpected geometry: "
                f"{original_geometry['type']}"
            )

        geometry = {
            "type": original_geometry["type"],
            "coordinates": convert_coordinates(
                original_geometry["coordinates"]
            )
        }

        # This lets the website match each boundary to
        # the corresponding zone ID from Oracle.
        properties["locationid"] = int(location_id)

        features.append({
            "type": "Feature",
            "properties": properties,
            "geometry": geometry
        })


    if len(features) < 200:
        raise ValueError(
            f"Only {len(features)} zones were found. "
            "The full taxi-zone dataset was expected."
        )


    # Save the GeoJSON only after conversion succeeds.
    temporary_path = output_path.with_suffix(
        ".geojson.tmp"
    )

    with temporary_path.open(
        "w",
        encoding="utf-8"
    ) as file:

        json.dump(
            {
                "type": "FeatureCollection",
                "features": features
            },
            file
        )

    temporary_path.replace(output_path)

    print("Created:", output_path)
    print("Taxi-zone boundaries:", len(features))