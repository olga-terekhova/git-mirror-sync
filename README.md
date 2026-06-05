# git-mirror-sync

## Why This Exists
A git repo owner might want to git track some artefacts which are not supposed to be part of a public repository.  
This project suggests a workflow in which the owner tracks everything in a private repository and publishes a partial mirror in a public repository, in which some directories are excluded.  

## Directory Structure

```
git-mirror-sync/
    docker-compose.yml
    Dockerfile
    workspace/
        sync-mirror.sh
        projects/
            project-a/
                config.env
                exclude-paths.txt
                rename-paths.txt
            project-b/
                config.env
                exclude-paths.txt
                rename-paths.txt
```

## Usage:

For a dry-run (nothing is getting pushed):
```
docker compose run --rm mirror-sync <project-a> --dry-run
```

For a final run:
```
docker compose run --rm mirror-sync <project-a>
```
