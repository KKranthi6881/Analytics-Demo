"""
Utils module for EcoSystems
"""
import json
from dataclasses import dataclass
from os import environ as env
from typing import Dict, List

import requests


@dataclass
class Config:
    """
    Configuration class
    """

    api_key: str
    endpoints: List[str]
    base_url: str
    request_timeout: int
    encoding: str
    schema_name: str = "ecosystems"
    backfill_hours = 24
    overlapping_hours = 2

    @classmethod
    def from_env(cls):
        """
        Get the values
        """
        return cls(
            api_key=env.get("ECOSYSTEMS_API_KEY"),
            base_url="https://doclib.ecosystems.us/api/v1/",
            endpoints=[
                {
                    "name": "document",
                    "api_url": "document/",
                    "params": "createDateStart=%s&createDateEnd=%s&offset=%s&limit=%s",
                    "table_name": "DOCUMENT",
                },
                {"name": "cva", "api_url": "vivien/cva?all=true", "table_name": "CVA"},
            ],
            request_timeout=120,
            encoding="utf-8",
        )


class JsonUtils:
    """
    Utils class for json transformation and filtering
    """

    headers = {"Authorization": env.get("ECOSYSTEMS_API_KEY")}

    def __init__(self):
        pass

    @staticmethod
    def flatten_json(data: Dict) -> Dict:
        """
        Flatten nested JSON structure into a single level dictionary.
        """
        flattened = {}

        def flatten(x, name: str = "") -> None:
            if isinstance(x, dict):
                for key in x:
                    flatten(x[key], f"{name}{key}_")
            elif isinstance(x, list):
                for i, item in enumerate(x):
                    flatten(item, f"{name}{i}_")
            else:
                flattened[name[:-1]] = x

        flatten(data)
        return flattened

    @staticmethod
    def enrich_json(data: dict, enrichment_data: tuple) -> dict:
        """
        Enriches JSON data with additional fields from enrichment data tuple.

        Args:
            data: Original dictionary to enrich
            enrichment_data: Tuple containing key-value pair to add to the data
                in format (field_name, field_value)

        Returns:
            Dictionary with added enrichment fields
        """
        if not isinstance(data, dict):
            raise TypeError("Input data must be a dictionary")

        if not isinstance(enrichment_data, tuple) or len(enrichment_data) != 2:
            raise ValueError("Enrichment data must be a 2-element tuple")

        enriched_data = data.copy()
        field_name, field_value = enrichment_data
        enriched_data[field_name] = field_value

        return enriched_data

    def get_response(self, url: str) -> requests.Response:
        """
        get response from the server
        """
        try:
            response = requests.get(url=url, headers=self.headers, timeout=120)
            response.raise_for_status()

            return response
        except requests.ConnectionError as e:
            raise ConnectionError("Error requesting job") from e

    @staticmethod
    def convert_response_to_json(response: requests.Response):
        """
        Convert Response object to json
        """
        return json.loads(response.text)

    def get_response_as_dict(self, url):
        """
        get prepared response in json format
        """
        response = self.get_response(url=url)

        return self.convert_response_to_json(response=response)
