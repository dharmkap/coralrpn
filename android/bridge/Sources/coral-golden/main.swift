// Writes the golden vectors to stdout:
//   swift run coral-golden > ../../shared/golden/vectors.json
import CoralGolden

print(GoldenVectors.fileContents(), terminator: "")
