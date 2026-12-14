package telegram

import (
	"github.com/tuomas-lb/ember-claw/internal/third_party/picoclaw/pkg/bus"
	"github.com/tuomas-lb/ember-claw/internal/third_party/picoclaw/pkg/channels"
	"github.com/tuomas-lb/ember-claw/internal/third_party/picoclaw/pkg/config"
)

func init() {
	channels.RegisterFactory("telegram", func(cfg *config.Config, b *bus.MessageBus) (channels.Channel, error) {
		return NewTelegramChannel(cfg, b)
	})
}
