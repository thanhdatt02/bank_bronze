from etl import load
from etl import extract


def main():
    load.run()
    extract.run()

if __name__ == "__main__":
    main()
