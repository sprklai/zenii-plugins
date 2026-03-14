CXX = g++
CXXFLAGS = -std=c++17 -O2 -I vendor
TARGET = base64-tool

$(TARGET): main.cpp
	$(CXX) $(CXXFLAGS) -o $(TARGET) main.cpp

clean:
	rm -f $(TARGET)

.PHONY: clean
