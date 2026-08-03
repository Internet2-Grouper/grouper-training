# Grouper AI with Ollama and Open WebUI


This does not work in the VM because there is not enough disk space.


## Setup

### ollama

Start up the ollama container. There are settings to use the GPU. Maybe these need to be commented in docker-compose.yml if you don't have a GPU.

```
docker-compose up -d ollama
```

Choose models to download from https://ollama.com/library?sort=popular and get the tags

```
docker-compose exec ollama bash
ollama pull llama3.2:3b
ollama list
```

### grouper-mcp

```
chmod a+rw grouper-mcp/logs/
docker-compose build grouper-mcp
docker-compose up -d grouper-mcp
```

Test with url http://localhost:3000/docs


### openwebui

Start up the open-webui container

```
docker-compose up -d open-webui
```

Go to http://localhost:8080/ . Click on Get Started and create an admin account

Note the downloaded model(s) from the dropdown.


#### Grouper MCP tool

(Need this?) Username (upper right) > Admin Panel > Settings > Connections > Direct connections > Enable

Username (upper right) > Admin Panel > Settings > External Tools > Add

- Type: MCP
- URL: http://grouper-mcp:3000
- Auth: Bearer "supersecret"
- ID: grouper_mcp_01
- Name: Grouper MCP
- Visibility: Public

RESTART THE SERVER

```
docker-compose restart open-webui
```

Refresh http://localhost:8080 because you will need to log in again. Pages won't work well otherwise.

#### GTE Expert model

Workspace > Models > New Model

- Name: GTE Expert
- Base model: Select one
- Description: Has knowledge of our institutional Grouper groups and memberships. Can run tools to fetch realtime information
- System prompt: You have knowledge of our institutional Grouper installation and group layout. You know to use the grouper_mcp tool to query realtime data. When asked for data, *do not make up false answers*. When you are unable to use the grouper_mcp tool, explain why.
- Knowledge: Upload from context/GTE-intro.md
- Tools: Select Grouper MCP
- Capabilities: Disable Vision, Web Search, Image generation


## Test

Go to http://localhost:8080 and open a new chat. Select GTE Expert as the model
