# SenPlayer Pro POC - Theos Makefile
# 目标: com.wuziqi.SenPlayer

# Theos 环境变量
THEOS_DEVICE_IP = localhost
THEOS_DEVICE_PORT = 2222

# 目标平台设置
TARGET = iphone:clang:latest:15.0
ARCHS = arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SenPlayerProPOC

# 源文件
SenPlayerProPOC_FILES = Tweak.x

# 编译选项
SenPlayerProPOC_CFLAGS = -fobjc-arc -Wno-unused-variable -Wno-unused-function

# 链接框架
SenPlayerProPOC_FRAMEWORKS = Foundation UIKit

# 仅注入到 SenPlayer 进程
SenPlayerProPOC_INSTALL_PATH = /Library/MobileSubstrate/DynamicLibraries

include $(THEOS_MAKE_PATH)/tweak.mk

# 安装后重启 SpringBoard (可选)
after-install::
	install.exec "killall -9 SenPlayer 2>/dev/null; true"

