package whatsapp

import (
	"path/filepath"

	"github.com/tuomas-lb/ember-claw/internal/third_party/picoclaw/pkg/bus"
	"github.com/tuomas-lb/ember-claw/internal/third_party/picoclaw/pkg/channels"
	"github.com/tuomas-lb/ember-claw/internal/third_party/picoclaw/pkg/config"
)

func init() {
	channels.RegisterFactory("whatsapp_native", func(cfg *config.Config, b *bus.MessageBus) (channels.Channel, error) {
		waCfg := cfg.Channels.WhatsApp
		storePath := waCfg.SessionStorePath
		if storePath == "" {
			storePath = filepath.Join(cfg.WorkspacePath(), "whatsapp")
		}
		return NewWhatsAppNativeChannel(waCfg, b, storePath)
	})
}
