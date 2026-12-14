//go:build !whatsapp_native

package whatsapp

import (
	"fmt"

	"github.com/tuomas-lb/ember-claw/internal/third_party/picoclaw/pkg/bus"
	"github.com/tuomas-lb/ember-claw/internal/third_party/picoclaw/pkg/channels"
	"github.com/tuomas-lb/ember-claw/internal/third_party/picoclaw/pkg/config"
)

// NewWhatsAppNativeChannel returns an error when the binary was not built with -tags whatsapp_native.
// Build with: go build -tags whatsapp_native ./cmd/...
func NewWhatsAppNativeChannel(
	cfg config.WhatsAppConfig,
	bus *bus.MessageBus,
	storePath string,
) (channels.Channel, error) {
	return nil, fmt.Errorf("whatsapp native not compiled in; build with -tags whatsapp_native")
}
